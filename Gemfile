source 'https://rubygems.org'
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

# Declare your gem's dependencies in thecore_ui_rails_admin.gemspec.
# Bundler will treat runtime dependencies like base dependencies, and
# development dependencies will be added by default to the :development group.
gemspec

# Test-only: the dummy app (test/dummy) boots a full Rails on PostgreSQL, never SQLite.
gem 'rails', '~> 8.1'
gem 'sprockets-rails'
gem 'pg'
# What every Thecore host provides and this gem's models use (Api::Printer, RailsAdmin::Printer, NonCrudEndpoints).
gem 'rails_admin', '~> 3.3'
gem 'model_driven_api', '~> 3.20'
gem 'thecore_background_jobs', '~> 3.0'