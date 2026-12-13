require "test_helper"
require "socket"
require "minitest/mock"

class PrinterTest < ActiveSupport::TestCase
  include PrintFixtures

  setup { Printer.clear_online_cache }

  test "PRN-014 required fields and defaults" do
    printer = Printer.new

    assert_not printer.valid?
    assert_equal({ print_template: ["must exist", "can't be blank"], name: ["can't be blank"], ip: ["can't be blank"] },
                 printer.errors.to_hash)
    assert_equal 9100, printer.port
    assert_equal false, printer.default
    assert_nil printer.temperature
  end

  test "PRN-015 ip is an IPv4 or IPv6 address or a host name" do
    template = template_with
    ["192.0.2.10", "2001:db8::1", "zebra-01", "printer.example.com", "printer.example.com.", "localhost"].each do |ip|
      assert Printer.new(name: "P", ip: ip, port: 9100, print_template: template).valid?, "#{ip} should be valid"
    end
    ["not an ip; rm -rf", "zebra 01", "-zebra", "zebra_01", "a..b", "x" * 64].each do |ip|
      printer = Printer.new(name: "P", ip: ip, port: 9100, print_template: template)
      assert_not printer.valid?, "#{ip} should be invalid"
      assert_equal ["is not an IP address or a host name"], printer.errors[:ip]
    end
  end

  test "PRN-015 port is an integer in 1..65535" do
    template = template_with
    [1, 9100, 65_535, "9100"].each do |port|
      assert Printer.new(name: "P", ip: "192.0.2.10", port: port, print_template: template).valid?, "#{port} should be valid"
    end
    [0, 65_536, 70_000, -1, "abc", 91.5].each do |port|
      printer = Printer.new(name: "P", ip: "192.0.2.10", port: port, print_template: template)
      assert_not printer.valid?, "#{port} should be invalid"
      assert_not_empty printer.errors[:port]
    end
  end

  test "PRN-015 an existing row with a bad address is untouched until edited" do
    printer = printer_with
    printer.update_columns(ip: "not an ip; rm -rf", port: 70_000)

    assert_equal "not an ip; rm -rf", Printer.find(printer.id).ip
    assert_not Printer.find(printer.id).valid?
  end

  test "PRN-016 a print template in use cannot be destroyed" do
    printer = printer_with
    template = printer.print_template

    assert_not template.destroy
    assert_equal ["Cannot delete record because dependent printers exist"], template.errors[:base]
    assert PrintTemplate.exists?(template.id)
    assert Printer.exists?(printer.id)
  end

  test "PRN-016 a print template nobody uses can be destroyed" do
    template = template_with

    assert template.destroy
    assert_not PrintTemplate.exists?(template.id)
  end

  test "PRN-017 is_online is true with a listener, false with the port closed or no address" do
    server = TCPServer.new("127.0.0.1", 0)
    port = server.addr[1]
    printer = printer_with(ip: "127.0.0.1", port: port)

    assert_equal true, printer.is_online

    server.close
    Printer.clear_online_cache
    assert_equal false, printer.is_online

    Printer.clear_online_cache
    assert_equal false, Printer.new(ip: nil, port: nil).is_online
  ensure
    server&.close unless server&.closed?
  end

  test "PRN-017 the probe waits 0.5 s and any error counts as offline" do
    timeouts = []
    Socket.stub(:tcp, ->(_ip, _port, connect_timeout:) { timeouts << connect_timeout; raise Errno::ETIMEDOUT }) do
      assert_equal false, printer_with(ip: "10.255.255.1").is_online
    end
    assert_equal [0.5], timeouts

    Printer.clear_online_cache
    Socket.stub(:tcp, ->(*, **) { raise "anything" }) do
      assert_equal false, printer_with.is_online
    end
  end

  test "PRN-018 is_online answers from a 30 s per-printer cache" do
    printer = printer_with
    probes = 0
    clock = 1000.0
    fake_tcp = lambda do |*, **|
      probes += 1
      Struct.new(:close).new(nil)
    end

    Socket.stub(:tcp, fake_tcp) do
      Printer.stub(:online_clock, -> { clock }) do
        assert_equal true, printer.is_online
        assert_equal true, Printer.find(printer.id).is_online
        clock += 29.9
        assert_equal true, printer.is_online
        assert_equal 1, probes

        clock += 0.2
        assert_equal true, printer.is_online
        assert_equal 2, probes

        printer.update!(ip: "192.0.2.11")
        assert_equal true, printer.is_online
        assert_equal 3, probes, "an edited address probes again"

        assert_equal true, printer_with.is_online
        assert_equal 4, probes, "each printer has its own entry"
      end
    end
  end

  test "PRN-018 an unsaved printer is probed every time" do
    probes = 0
    Socket.stub(:tcp, ->(*, **) { probes += 1; Struct.new(:close).new(nil) }) do
      printer = Printer.new(ip: "192.0.2.10", port: 9100)
      2.times { printer.is_online }
    end
    assert_equal 2, probes
  end
end
