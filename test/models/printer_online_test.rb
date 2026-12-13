# frozen_string_literal: true

require 'test_helper'
require 'socket'
require 'minitest/mock'

class PrinterOnlineTest < ActiveSupport::TestCase
  include PrintFixtures

  setup { Printer.clear_online_cache }

  test 'PRN-017 is_online is true with a listener, false with the port closed or no address' do
    server = TCPServer.new('127.0.0.1', 0)
    port = server.addr[1]
    printer = printer_with(ip: '127.0.0.1', port: port)

    assert_equal true, printer.is_online

    server.close
    Printer.clear_online_cache
    assert_equal false, printer.is_online

    Printer.clear_online_cache
    assert_equal false, Printer.new(ip: nil, port: nil).is_online
  ensure
    server&.close unless server&.closed?
  end

  test 'PRN-017 the probe waits 0.5 s and any error counts as offline' do
    timeouts = []
    Socket.stub(:tcp, lambda { |_ip, _port, connect_timeout:|
      timeouts << connect_timeout
      raise Errno::ETIMEDOUT
    }) do
      assert_equal false, printer_with(ip: '10.255.255.1').is_online
    end
    assert_equal [0.5], timeouts

    Printer.clear_online_cache
    Socket.stub(:tcp, ->(*, **) { raise 'anything' }) do
      assert_equal false, printer_with.is_online
    end
  end

  test 'PRN-018 is_online answers from a 30 s per-printer cache' do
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

        printer.update!(ip: '192.0.2.11')
        assert_equal true, printer.is_online
        assert_equal 3, probes, 'an edited address probes again'

        assert_equal true, printer_with.is_online
        assert_equal 4, probes, 'each printer has its own entry'
      end
    end
  end

  test 'PRN-018 an unsaved printer is probed every time' do
    probes = 0
    Socket.stub(:tcp, lambda { |*, **|
      probes += 1
      Struct.new(:close).new(nil)
    }) do
      printer = Printer.new(ip: '192.0.2.10', port: 9100)
      2.times { printer.is_online }
    end
    assert_equal 2, probes
  end
end
