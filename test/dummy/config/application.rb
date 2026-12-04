require_relative "boot"

require "rails/all"

Bundler.require(*Rails.groups)
require "thecore_print_commons"

module Dummy
  class Application < Rails::Application
    config.load_defaults 7.0
    config.root = File.expand_path("..", __dir__)
    config.eager_load = false
    config.time_zone = "UTC"
    config.active_job.queue_adapter = :test
    # Only this gem's migrations run (test_helper.rb): the other engines' tables are not needed.
    config.active_record.maintain_test_schema = false
  end
end
