require "test_helper"
require "socket"
require "minitest/mock"

class PrintJobTest < ActiveJob::TestCase
  test "PRN-009 the text goes to ip:port over TCP and the connection is closed" do
    server = TCPServer.new("127.0.0.1", 0)
    received = receive_all(server)

    PrintJob.perform_now("127.0.0.1", server.addr[1], "^XA^FDWe all love DJ^FS^XZ")

    assert_equal "^XA^FDWe all love DJ^FS^XZ", received.value # read returns only once the job closed
  ensure
    server&.close
  end

  test "PRN-009 the arguments are plain JSON" do
    args = ["1.2.3.4", 9100, "^XAè^XZ"]

    assert_equal args, ActiveJob::Arguments.serialize(args)
    assert_enqueued_with(job: PrintJob, args: args) { PrintJob.perform_later(*args) }
  end

  test "PRN-010 a refused connection raises at once and the job is not retried" do
    server = TCPServer.new("127.0.0.1", 0)
    port = server.addr[1]
    server.close

    PrintJob.perform_later("127.0.0.1", port, "^XA^XZ")
    assert_raises(Errno::ECONNREFUSED) { perform_enqueued_jobs }
    assert_no_enqueued_jobs only: PrintJob
    assert_empty PrintJob.rescue_handlers
  end

  test "PRN-010 the connect timeout is 5 seconds" do
    timeouts = []
    fake_tcp = lambda do |_ip, _port, connect_timeout:|
      timeouts << connect_timeout
      raise Errno::ETIMEDOUT, "user specified timeout"
    end

    Socket.stub(:tcp, fake_tcp) do
      assert_raises(Errno::ETIMEDOUT) { PrintJob.perform_now("10.255.255.1", 9100, "^XA^XZ") }
    end
    assert_equal [5], timeouts
  end

  test "PRN-011 the installation's default queue" do
    with_compose_project_name("acme") { assert_equal "acme_default", PrintJob.new.queue_name }
    with_compose_project_name(nil) { assert_equal "notset_default", PrintJob.new.queue_name }
    with_compose_project_name("") { assert_equal "notset_default", PrintJob.new.queue_name }
  end

  test "PRN-012 a large text arrives whole" do
    server = TCPServer.new("127.0.0.1", 0)
    received = receive_all(server, slow: true)
    text = "A" * 5_000_000

    PrintJob.perform_now("127.0.0.1", server.addr[1], text)

    assert_equal 5_000_000, received.value.bytesize
  ensure
    server&.close
  end

  test "PRN-013 a blank address or port raises ArgumentError before any connection" do
    Socket.stub(:tcp, ->(*) { flunk "connected" }) do
      [[nil, 9100], ["", 9100], ["  ", 9100], ["192.0.2.10", nil], ["192.0.2.10", ""]].each do |ip, port|
        assert_raises(ArgumentError) { PrintJob.perform_now(ip, port, "^XA^XZ") }
      end
    end
  end

  private

  # A listener that reads until the job closes the connection; slow reads let the kernel buffers
  # fill, as a printer does.
  def receive_all(server, slow: false)
    Thread.new do
      client = server.accept
      data = +""
      while (chunk = client.read(64 * 1024))
        data << chunk
        sleep 0.001 if slow
      end
      client.close
      data
    end
  end

  def with_compose_project_name(value)
    previous = ENV.fetch("COMPOSE_PROJECT_NAME", nil)
    ENV["COMPOSE_PROJECT_NAME"] = value
    yield
  ensure
    ENV["COMPOSE_PROJECT_NAME"] = previous
  end
end
