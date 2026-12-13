# frozen_string_literal: true

require 'test_helper'

class ApiConfigurationTest < ActiveSupport::TestCase
  include PrintFixtures

  test 'PRN-020 every printer JSON carries is_online' do
    assert_equal({ except: [], methods: %i[assets_paths rich_content_html is_online] }, Printer.json_attrs)
    assert_equal({ except: [], methods: %i[assets_paths rich_content_html] }, PrintTemplate.json_attrs)

    Printer.clear_online_cache
    json = printer_with(ip: '127.0.0.1', port: 1).as_json(Printer.json_attrs)
    assert_equal false, json['is_online']
  end
end
