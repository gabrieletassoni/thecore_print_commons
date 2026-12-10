require_relative "boot"

require "rails/all"

# sprockets/propshaft are not in this gem's dependency closure (the host brings its asset
# pipeline), but thecore_backend_commons' config/initializers/application_config.rb sets
# `config.assets.prefix` at boot: a no-op stub stands in for config.assets, as in
# thecore_backend_commons' and thecore_download_documents' Dummy apps.
stub_class = Class.new do
  def method_missing(name, *args, &block)
    name_s = name.to_s
    return false if name_s.end_with?("?")
    return nil   if name_s.end_with?("=") || args.any? || block
    ivar = :"@_s_#{name_s.gsub(/\W/, "_")}"
    instance_variable_get(ivar) || instance_variable_set(ivar, self.class.new)
  end
  def respond_to_missing?(name, *) = name.to_s != "to_ary"
end

Rails::Application::Configuration.prepend(Module.new do
  define_method(:assets) { @_stub_assets ||= stub_class.new }
end)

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
