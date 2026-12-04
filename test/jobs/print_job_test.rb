require "test_helper"
require "socket"

class PrintJobTest < ActiveJob::TestCase
  test "performing a print sends the text to the printer's ip and port" do
    server = TCPServer.new("127.0.0.1", 0)
    received = Thread.new do
      client = server.accept
      data = client.read
      client.close
      data
    end

    PrintJob.perform_now("127.0.0.1", server.addr[1], "^XA^FDWe all love DJ^FS^XZ")

    assert_equal "^XA^FDWe all love DJ^FS^XZ", received.value
  ensure
    server&.close
  end

  test "a print goes on the installation's default queue" do
    assert_equal "#{ENV["COMPOSE_PROJECT_NAME"]}_default", PrintJob.new.queue_name
  end
end
