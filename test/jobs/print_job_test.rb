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
    with_compose_project_name("imas") do
      assert_equal "imas_default", PrintJob.new.queue_name
    end
  end

  test "without an installation name a print goes on notset_default, like every other job" do
    with_compose_project_name(nil) do
      assert_equal "notset_default", PrintJob.new.queue_name
    end
    with_compose_project_name("") do
      assert_equal "notset_default", PrintJob.new.queue_name
    end
  end

  private

  def with_compose_project_name(value)
    previous = ENV["COMPOSE_PROJECT_NAME"]
    ENV["COMPOSE_PROJECT_NAME"] = value
    yield
  ensure
    ENV["COMPOSE_PROJECT_NAME"] = previous
  end
end
