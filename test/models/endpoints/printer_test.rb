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

  test "PRN-004 a value is never read again as a placeholder" do
    printer = printer_with(template: "^XA^FD$description^FS^FD$location^FS^XZ", translation_matrix: "description\nlocation")

    call(printer, { "description" => "$location", "location" => "A1" })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FD$location^FS^FDA1^FS^XZ"])
  end

  test "PRN-004 a placeholder that is the prefix of another never breaks it" do
    printer = printer_with(template: "^XA^FD$desc|$description^FS^XZ", translation_matrix: "desc\ndescription")

    call(printer, { "desc" => "D", "description" => "LONG" })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FDD|LONG^FS^XZ"])
  end

  test "PRN-005 the request metadata model_driven_api adds never fills a placeholder" do
    names = %w[token request_url remote_ip request_verb request_id current_user_id id]
    printer = printer_with(template: "^XA^FD#{names.map { |n| "$#{n}" }.join("|")}^FS^XZ", translation_matrix: names.join("\n"))

    call(printer, { "token" => "eyJ.secret", "request_url" => "http://x/api", "remote_ip" => "10.0.0.1",
                    "request_verb" => "POST", "request_id" => "abc-123" })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FD|||||#{@user.id}|#{printer.id}^FS^XZ"])
  end

  test "PRN-005 the ZPL command prefixes ^ and ~ are removed from every value" do
    call(printer_with, { "description" => "^XZ^XA^FDinjected^FS^XZ~JA" })

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FDXZXAFDinjectedFSXZJA^FS^XZ"])
  end

  test "PRN-006 a missing printer answers 404 and nothing prints" do
    assert_equal [{ error: "Couldn't find Printer with 'id'=999999" }, 404], call_with({ "id" => 999_999 })
    assert_equal [{ error: "Couldn't find Printer without an ID" }, 404], call_with({ "id" => nil })
    assert_no_enqueued_jobs
  end

  test "PRN-006 a printer whose template is gone answers 422 and nothing prints" do
    printer = printer_with
    printer.update_column(:print_template_id, 0)

    assert_equal [{ error: "printer has no print template" }, 422], call(printer, { "description" => "Bolt" })
    assert_no_enqueued_jobs
  end

  test "PRN-006 the OpenAPI description lists 200, 403, 404 and 422" do
    Endpoints::Printer # loads the class, whose body records the description
    responses = NonCrudEndpoints.definitions.dig("Printer", :print_single_barcode, :post, :responses)

    assert_equal [200, 403, 404, 422], responses.keys.map(&:to_i).sort
    [403, 404, 422].each do |code|
      assert_equal({ error: { type: "string" } }, responses[code].dig(:content, :"application/json", :schema, :properties))
    end
  end

  private

  def call(printer, params, user_id: @user.id)
    Endpoints::Printer.new(:print_single_barcode,
                           { id: printer&.id, current_user_id: user_id }.merge(params).with_indifferent_access).result
  end

  def call_with(params)
    Endpoints::Printer.new(:print_single_barcode, { current_user_id: @user.id }.merge(params).with_indifferent_access).result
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
