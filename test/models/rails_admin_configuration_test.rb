# frozen_string_literal: true

require 'test_helper'
require 'minitest/mock'

class RailsAdminConfigurationTest < ActiveSupport::TestCase
  include PrintFixtures

  def visible(section)
    section.fields.select(&:visible?).map(&:name)
  end

  test 'PRN-021 printers under Settings' do
    config = RailsAdmin.config(Printer)

    assert_equal I18n.t('admin.settings.label'), config.navigation_label
    assert_equal 'fa fa-print', config.navigation_icon
    assert_equal %i[name ip print_template default port is_online], visible(config.list)
    assert_equal %i[name description ip temperature print_template default port], visible(config.edit)
    assert_equal %i[name description ip temperature print_template default port], visible(config.show)
    assert_equal %i[name ip print_template default port is_online], visible(config.export)
  end

  test 'PRN-022 new printers default to port 9100' do
    assert_equal 9100, RailsAdmin.config(Printer).edit.fields.find { |f| f.name == :port }.default_value
  end

  test 'PRN-023 templates under printers' do
    config = RailsAdmin.config(PrintTemplate)

    assert_equal I18n.t('admin.settings.label'), config.navigation_label
    assert_equal 'fa fa-file-text', config.navigation_icon
    assert_equal Printer, config.parent
    assert_equal %i[name description], visible(config.list)
    assert_equal %i[name description template translation_matrix], visible(config.edit)
    assert_equal %i[name description template translation_matrix], visible(config.show)
  end

  test 'PRN-024 online shown as a thumb, exported as OK / KO' do
    printer = printer_with
    field = RailsAdmin.config(Printer).list.fields.find { |f| f.name == :is_online }.with(object: printer)

    assert field.read_only?
    Printer.stub(:online_cache, Concurrent::Map.new.tap do |m|
      m[printer.id] = [Printer.online_clock, [printer.ip, printer.port], true]
    end) do
      assert_equal "<strong style='color:green'>👍</strong>", field.pretty_value
      assert_equal "<strong style='color:green'>👍</strong>", field.formatted_value
      assert_equal 'OK', field.export_value
    end
    Printer.stub(:online_cache, Concurrent::Map.new.tap do |m|
      m[printer.id] = [Printer.online_clock, [printer.ip, printer.port], false]
    end) do
      assert_equal "<strong style='color:red'>👎</strong>", field.pretty_value
      assert_equal 'KO', field.export_value
    end
  end
end
