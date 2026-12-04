require "test_helper"
require "open3"

# test/dummy/config/boot.rb: the devcontainer's DATABASE_URL points at the host app's dev database,
# which this gem's test migrations must never touch.
class DummyBootTest < ActiveSupport::TestCase
  BOOT = File.expand_path("../dummy/config/boot.rb", __dir__)

  test "keeps DATABASE_URL's server and credentials but swaps in the test database" do
    url = database_url_after_boot(
      "DATABASE_URL" => "postgres://someone:secret@db:5432/mytask_imas_dev?pool=5",
      "THECORE_PRINT_COMMONS_TEST_DB" => "thecore_print_commons_test_x",
      "RAILS_ENV" => "test"
    )

    assert_equal "postgres://someone:secret@db:5432/thecore_print_commons_test_x?pool=5", url
  end

  test "without THECORE_PRINT_COMMONS_TEST_DB the test database is thecore_print_commons_test" do
    url = database_url_after_boot(
      "DATABASE_URL" => "postgresql://someone:secret@db:5432/mytask_imas_dev",
      "THECORE_PRINT_COMMONS_TEST_DB" => nil,
      "RAILS_ENV" => "test"
    )

    assert_equal "postgresql://someone:secret@db:5432/thecore_print_commons_test", url
  end

  private

  def database_url_after_boot(env)
    out, status = Open3.capture2(env, RbConfig.ruby, "-e", "load #{BOOT.dump}; print ENV['DATABASE_URL']")
    assert status.success?, "boot.rb failed"
    out
  end
end
