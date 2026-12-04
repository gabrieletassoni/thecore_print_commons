require "devise/orm/active_record"
Devise.setup do |config|
  config.mailer_sender = "test@example.invalid"
end
