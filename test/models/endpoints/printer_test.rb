require "test_helper"

class Endpoints::PrinterTest < ActiveJob::TestCase
  include PrintFixtures

  setup do
    @user = signed_in_user
  end

  test "PRN-001 a signed-in user may print" do
    printer = printer_with

    assert_equal 200, call(printer, { "description" => "Bolt" }).last
    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FDBolt^FS^XZ"])
  end

  test "PRN-001 without a user in current_user_id the action is refused and nothing prints" do
    printer = printer_with

    [nil, 0].each do |user_id|
      assert_raises(CanCan::AccessDenied) { call(printer, { "description" => "Bolt" }, user_id: user_id) }
    end
    assert_no_enqueued_jobs
  end

  test "PRN-001 a user the host's Ability refuses cannot print" do
    printer = printer_with
    refusing = Class.new(::Ability) do
      def initialize(user)
        super
        cannot :print_single_barcode, Printer
      end
    end

    with_ability(refusing) do
      error = assert_raises(CanCan::AccessDenied) { call(printer, { "description" => "Bolt" }) }
      assert_equal :print_single_barcode, error.action
      assert_equal printer, error.subject
    end
    assert_no_enqueued_jobs
  end


  test "PRN-002 it fills the template and enqueues the print on the installation's default queue" do
    printer = printer_with(template: "^XA^FD$description^FS^FD$location^FS^XZ", translation_matrix: "description\nlocation")
    previous, ENV["COMPOSE_PROJECT_NAME"] = ENV.fetch("COMPOSE_PROJECT_NAME", nil), "imas"

    result = call(printer, { "description" => "Bolt", "location" => "A1" })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FDBolt^FS^FDA1^FS^XZ"], queue: "imas_default")
    assert_equal [{ info: "Print job sent in background to 192.0.2.10 on port 9100" }, 200], result
  ensure
    ENV["COMPOSE_PROJECT_NAME"] = previous
  end

  test "PRN-002 without an installation name the print goes on notset_default" do
    previous, ENV["COMPOSE_PROJECT_NAME"] = ENV.fetch("COMPOSE_PROJECT_NAME", nil), nil

    call(printer_with, { "description" => "Bolt" })

    assert_enqueued_with(job: PrintJob, queue: "notset_default")
  ensure
    ENV["COMPOSE_PROJECT_NAME"] = previous
  end

  # A blank line once turned the template into nil, and the next placeholder raised (500).
  test "PRN-003 each stripped, non-blank matrix line names a placeholder" do
    printer = printer_with(template: "^XA^FD$description^FS^FD$location^FS^XZ",
                           translation_matrix: "  description  \r\n\n  \nlocation\n")

    call(printer, { "description" => "Bolt M8", "location" => "A1" })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FDBolt M8^FS^FDA1^FS^XZ"])
  end

  test "PRN-003 a missing or nil parameter prints empty" do
    printer = printer_with(template: "^XA^FD$description^FS^FD$serial^FS^XZ", translation_matrix: "description\nserial")

    call(printer, { "description" => nil })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FD^FS^FD^FS^XZ"])
  end

  test "PRN-003 numbers print as text, Arrays and Hashes as their inspect" do
    printer = printer_with(template: "^XA^FD$quantity|$list|$hash^FS^XZ", translation_matrix: "quantity\nlist\nhash")

    call(printer, { "quantity" => 3, "list" => %w[a b], "hash" => { "x" => 1 } })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FD3|#{%w[a b].inspect}|#{{ "x" => 1 }.inspect}^FS^XZ"])
  end

  # gsub with a replacement string reads "\\0", "\\1", "\\&" as back-references.
  test "PRN-003 backslashes in a parameter print as sent" do
    call(printer_with, { "description" => 'Path \\0 \\& end' })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, '^XA^FDPath \\0 \\& end^FS^XZ'])
  end

  test "PRN-003 a nil matrix replaces nothing, and quantity and the default flag play no part" do
    printer = printer_with(template: "^XA^FD$description^FS^XZ", translation_matrix: nil)
    printer.update!(default: true)

    call(printer, { "description" => "Bolt", "quantity" => 5 })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FD$description^FS^XZ"])
    assert_equal 1, enqueued_jobs.size
  end

  test "PRN-007 an unreachable printer still answers 200: the job fails later" do
    printer = printer_with(ip: "127.0.0.1", port: 1)

    assert_equal [{ info: "Print job sent in background to 127.0.0.1 on port 1" }, 200], call(printer, { "description" => "Bolt" })
    assert_enqueued_jobs 1, only: PrintJob
  end

  test "PRN-008 the answer names the printer's address and port" do
    info = call(printer_with, { "description" => "Bolt" }).first[:info]

    assert_includes info, "192.0.2.10"
    assert_includes info, "9100"
  end

  private

  def call(printer, params, user_id: @user.id)
    Endpoints::Printer.new(:print_single_barcode,
                           { id: printer&.id, current_user_id: user_id }.merge(params).with_indifferent_access).result
  end

  def with_ability(klass)
    original = ::Ability
    Object.send(:remove_const, :Ability)
    Object.const_set(:Ability, klass)
    yield
  ensure
    Object.send(:remove_const, :Ability)
    Object.const_set(:Ability, original)
  end
end
