require "test_helper"

class PrintTemplateTest < ActiveSupport::TestCase
  test "PRN-019 required fields" do
    template = PrintTemplate.new

    assert_not template.valid?
    assert_equal({ name: ["can't be blank"], template: ["can't be blank"] }, template.errors.to_hash)
    assert PrintTemplate.new(name: "T", template: "^XA^XZ").valid?
  end
end
