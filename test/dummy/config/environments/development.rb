# Only `bin/rails db:create` (the ATOM CI line's test job) boots the Dummy app in development.
Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = false
  config.active_storage.service = :test if config.respond_to?(:active_storage)
end
