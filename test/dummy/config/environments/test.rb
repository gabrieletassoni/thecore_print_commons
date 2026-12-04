Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = false
  config.action_controller.allow_forgery_protection = false
  config.active_support.deprecation = :stderr
  config.active_storage.service = :test if config.respond_to?(:active_storage)
end
