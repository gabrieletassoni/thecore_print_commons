require "test_helper"

# thecore ADR 0017: every job is an ActiveJob job run by the installation's queue backend, nothing
# talks to Sidekiq. A native Sidekiq worker left behind would be enqueued in Redis and never run.
class EveryJobLoadsTest < ActiveSupport::TestCase
  GEM_ROOT = File.expand_path("../..", __dir__)

  test "every job class of the gem loads and is an ActiveJob job" do
    files = Dir[File.join(GEM_ROOT, "app/{jobs,workers}/**/*.rb")]
    assert_not_empty files

    files.each do |file|
      name = file.delete_prefix(File.join(GEM_ROOT, "app/")).sub(%r{\A(jobs|workers)/}, "").delete_suffix(".rb").camelize
      assert_operator name.constantize, :<, ActiveJob::Base, "#{name} must be an ActiveJob job"
    end
  end

  test "no Sidekiq constant is left in the gem" do
    offenders = Dir[File.join(GEM_ROOT, "{app,config,lib}/**/*.rb")].select { |f| File.read(f).include?("Sidekiq") }
    assert_empty offenders
  end
end
