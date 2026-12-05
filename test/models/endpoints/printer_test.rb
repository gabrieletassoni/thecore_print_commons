require "test_helper"

class Endpoints::PrinterTest < ActiveJob::TestCase
  test "print_single_barcode enqueues a PrintJob with the printer's ip, port and the filled template" do
    template = PrintTemplate.create!(name: "Label", template: "^XA^FD$description^FS^XZ", translation_matrix: "description")
    printer = Printer.create!(name: "Zebra", ip: "192.0.2.10", port: 9100, print_template: template)

    previous, ENV["COMPOSE_PROJECT_NAME"] = ENV["COMPOSE_PROJECT_NAME"], "imas"

    endpoint = Endpoints::Printer.new(:print_single_barcode, { id: printer.id, "description" => "Bolt M8" }.with_indifferent_access)

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FDBolt M8^FS^XZ"], queue: "imas_default")
    assert_equal [{ info: "Print job sent in background to 192.0.2.10 on port 9100" }, 200], endpoint.result
  ensure
    ENV["COMPOSE_PROJECT_NAME"] = previous
  end

  # A blank line in the translation matrix used to turn the template into nil (the inject block
  # returned nil), so the next placeholder raised NoMethodError and the call answered 500.
  test "blank lines in the translation matrix are ignored" do
    printer = printer_with(template: "^XA^FD$description^FS^FD$location^FS^XZ", translation_matrix: "description\n\n  \nlocation\n")

    print_single_barcode(printer, "description" => "Bolt M8", "location" => "A1")

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FDBolt M8^FS^FDA1^FS^XZ"])
  end

  # A placeholder the request does not send used to raise TypeError (gsub with nil): it is
  # printed empty, as a parameter sent blank already was.
  test "a placeholder without its parameter is printed empty" do
    printer = printer_with(template: "^XA^FD$description^FS^FD$serial^FS^XZ", translation_matrix: "description\nserial")

    print_single_barcode(printer, "description" => "Bolt M8")

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FDBolt M8^FS^FD^FS^XZ"])
  end

  # JSON numbers (quantity) arrive as Integer, which gsub refused with TypeError.
  test "a numeric parameter is printed as text" do
    printer = printer_with(template: "^XA^FD$quantity^FS^XZ", translation_matrix: "quantity")

    print_single_barcode(printer, "quantity" => 3)

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, "^XA^FD3^FS^XZ"])
  end

  # gsub with a replacement string reads "\\0", "\\1", "\\&" as back-references.
  test "backslashes in a parameter are printed as sent" do
    printer = printer_with(template: "^XA^FD$description^FS^XZ", translation_matrix: "description")

    print_single_barcode(printer, "description" => 'Path \\0 \\& end')

    assert_enqueued_with(job: PrintJob, args: ["192.0.2.10", 9100, '^XA^FDPath \\0 \\& end^FS^XZ'])
  end

  private

  def printer_with(template:, translation_matrix:)
    print_template = PrintTemplate.create!(name: "Label", template: template, translation_matrix: translation_matrix)
    Printer.create!(name: "Zebra", ip: "192.0.2.10", port: 9100, print_template: print_template)
  end

  def print_single_barcode(printer, params)
    endpoint = Endpoints::Printer.new(:print_single_barcode, { id: printer.id }.merge(params).with_indifferent_access)
    assert_equal 200, endpoint.result.last
  end
end
