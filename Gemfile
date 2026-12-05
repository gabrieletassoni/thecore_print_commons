source 'https://rubygems.org'

# Runtime dependencies are declared in thecore_print_commons.gemspec.
gemspec

# Test suite: a dummy app (test/dummy) on PostgreSQL only, never SQLite. The gemspec declares no
# Rails dependency (host apps bring it), so the suite pins the Rails line it is tested against:
# Rails 8.1, like every release/3 host (thecore#41).
gem "rails", "~> 8.1", ">= 8.1.4.1"
gem "sprockets-rails"
gem "pg", "~> 1.1"
# Rails' test runner breaks on minitest 6.
gem "minitest", "~> 5.25"
# JUnit XML report in CI (test/support/junit_report.rb, only when JUNIT_REPORT_DIR is set).
gem "minitest-reporters", "~> 1.8"
# What every Thecore host provides and this gem's models use (Api::Printer, RailsAdmin::Printer, NonCrudEndpoints).
gem "rails_admin", "~> 3.3"
gem "model_driven_api", "~> 3.20"
