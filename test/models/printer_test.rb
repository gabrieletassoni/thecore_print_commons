# frozen_string_literal: true

require 'test_helper'

class PrinterTest < ActiveSupport::TestCase
  include PrintFixtures

  test 'PRN-014 required fields and defaults' do
    printer = Printer.new

    assert_not printer.valid?
    assert_equal({ print_template: ['must exist', "can't be blank"], name: ["can't be blank"], ip: ["can't be blank"] },
                 printer.errors.to_hash)
    assert_equal 9100, printer.port
    assert_equal false, printer.default
    assert_nil printer.temperature
  end

  test 'PRN-015 ip is an IPv4 or IPv6 address or a host name' do
    template = template_with
    ['192.0.2.10', '2001:db8::1', 'zebra-01', 'printer.example.com', 'printer.example.com.', 'localhost'].each do |ip|
      assert Printer.new(name: 'P', ip: ip, port: 9100, print_template: template).valid?, "#{ip} should be valid"
    end
    ['not an ip; rm -rf', 'zebra 01', '-zebra', 'zebra_01', 'a..b', 'x' * 64].each do |ip|
      printer = Printer.new(name: 'P', ip: ip, port: 9100, print_template: template)
      assert_not printer.valid?, "#{ip} should be invalid"
      assert_equal ['is not an IP address or a host name'], printer.errors[:ip]
    end
  end

  test 'PRN-015 port is an integer in 1..65535' do
    template = template_with
    [1, 9100, 65_535, '9100'].each do |port|
      assert Printer.new(name: 'P', ip: '192.0.2.10', port: port, print_template: template).valid?,
             "#{port} should be valid"
    end
    [0, 65_536, 70_000, -1, 'abc', 91.5].each do |port|
      printer = Printer.new(name: 'P', ip: '192.0.2.10', port: port, print_template: template)
      assert_not printer.valid?, "#{port} should be invalid"
      assert_not_empty printer.errors[:port]
    end
  end

  test 'PRN-015 an existing row with a bad address is untouched until edited' do
    printer = printer_with
    printer.update_columns(ip: 'not an ip; rm -rf', port: 70_000) # rubocop:disable Rails/SkipsModelValidations -- an old row

    assert_equal 'not an ip; rm -rf', Printer.find(printer.id).ip
    assert_not Printer.find(printer.id).valid?
  end
end
