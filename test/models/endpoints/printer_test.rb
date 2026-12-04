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
end
