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

  test 'PRN-016 a print template in use cannot be destroyed' do
    printer = printer_with
    template = printer.print_template

    assert_not template.destroy
    assert_equal ['Cannot delete record because dependent printers exist'], template.errors[:base]
    assert PrintTemplate.exists?(template.id)
    assert Printer.exists?(printer.id)
  end

  test 'PRN-016 a print template nobody uses can be destroyed' do
    template = template_with

    assert template.destroy
    assert_not PrintTemplate.exists?(template.id)
  end
end
