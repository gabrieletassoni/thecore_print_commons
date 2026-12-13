# Configure Rails Environment
ENV["RAILS_ENV"] = "test"

require_relative "dummy/config/environment"

# PostgreSQL only (test/dummy/config/database.yml). Create the database if missing and run this
# gem's migrations, the Dummy app's Active Storage / Action Text tables (thecore_backend_commons gives
# every record attachments, which destroy reads), thecore_settings' (thecore_backend_commons reads a
# Setting on every record save) and thecore_auth_commons' (the users whose Ability
# print_single_barcode checks, PRN-001); the other engines' tables are not needed by these tests.
begin
  ActiveRecord::Base.connection.verify!
rescue ActiveRecord::NoDatabaseError
  ActiveRecord::Tasks::DatabaseTasks.create_current("test")
end
ActiveRecord::MigrationContext.new([
  File.expand_path("../db/migrate", __dir__),
  File.expand_path("dummy/db/migrate", __dir__),
  File.join(Gem.loaded_specs.fetch("thecore_settings").full_gem_path, "db/migrate"),
  File.join(Gem.loaded_specs.fetch("thecore_auth_commons").full_gem_path, "db/migrate")
]).migrate
ActiveRecord::Base.connection.schema_cache.clear!
[Printer, PrintTemplate].each(&:reset_column_information)

require "rails/test_help"
require_relative "support/junit_report"
require_relative "support/print_fixtures"
