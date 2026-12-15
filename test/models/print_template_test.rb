# frozen_string_literal: true

require 'test_helper'

class PrintTemplateTest < ActiveSupport::TestCase
  include PrintFixtures

  test 'PRN-019 required fields' do
    template = PrintTemplate.new

    assert_not template.valid?
    assert_equal({ name: ["can't be blank"], template: ["can't be blank"] }, template.errors.to_hash)
    assert PrintTemplate.new(name: 'T', template: '^XA^XZ').valid?
  end

  test 'PRN-016 a print template in use cannot be destroyed, and the message names its printers' do
    printer = printer_with
    template = printer.print_template

    assert_not template.destroy
    assert_equal ['This print template is used by 1 printer (Zebra): assign it another template before deleting it'],
                 template.errors[:base]
    assert PrintTemplate.exists?(template.id)
    assert Printer.exists?(printer.id)
  end

  test 'PRN-016 the message names at most five printers and is translated' do
    template = template_with
    %w[P1 P2 P3 P4 P5 P6 P7].each do |name|
      Printer.create!(name: name, ip: '192.0.2.10', port: 9100, print_template: template)
    end

    I18n.with_locale(:it) do
      assert_not template.destroy
      assert_equal ['Questo modello di stampa è usato da 7 stampanti (P1, P2, P3, P4, P5 e altre 2): ' \
                    'assegna loro un altro modello prima di cancellarlo'], template.errors[:base]
    end
    assert_equal 7, template.printers.count
  end

  test 'PRN-016 a print template nobody uses can be destroyed' do
    template = template_with

    assert template.destroy
    assert_not PrintTemplate.exists?(template.id)
  end
end
