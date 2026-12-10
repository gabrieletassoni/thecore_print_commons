require_relative "lib/thecore_print_commons/version"

Gem::Specification.new do |s|
  s.name        = "thecore_print_commons"
  s.version     = ThecorePrintCommons::VERSION
  s.authors     = ["Gabriele Tassoni"]
  s.email       = ["gabriele.tassoni@gmail.com"]
  s.homepage    = "https://github.com/gabrieletassoni/thecore_print_commons"
  s.summary     = "Network label printers for Thecore apps"
  s.description = "Thecore ATOM: Printer and PrintTemplate models, their RailsAdmin and API configuration, " \
                  "and PrintJob, which sends raw ZPL to a network printer over TCP in the background."
  s.license     = "MIT"
  # Rails 8.1, which every release/3 host runs, needs Ruby 3.2.
  s.required_ruby_version = ">= 3.2"

  s.metadata["allowed_push_host"] = "https://rubygems.org"
  s.metadata["homepage_uri"] = s.homepage
  s.metadata["source_code_uri"] = "https://github.com/gabrieletassoni/thecore_print_commons"
  s.metadata["changelog_uri"] = "https://github.com/gabrieletassoni/thecore_print_commons/blob/release/3/CHANGELOG.md"

  s.files = Dir["{app,config,db,lib}/**/*", "MIT-LICENSE", "Rakefile", "README.md"]

  # 3.15 is the first thecore_backend_commons that leaves background jobs to thecore_background_jobs
  # 3.1+ (Solid Queue): an older one still sets the :sidekiq adapter, which no longer exists.
  s.add_dependency "rails", ">= 8.1", "< 8.2"
  s.add_dependency "thecore_backend_commons", "~> 3.15"
  # PrintJob's queue (ThecoreBackgroundJobs.queue_name). No cycle: thecore_background_jobs depends
  # only on solid_queue, mission_control-jobs, thecore_settings and redis-client.
  s.add_dependency "thecore_background_jobs", "~> 3.2"
  # Api::Printer and Endpoints::Printer (NonCrudEndpoints, ModelDrivenApi), RailsAdmin::Printer and
  # RailsAdmin::PrintTemplate (RailsAdmin DSL, Thecore's RailsAdmin UI): declared here, not assumed
  # from the host. Floors are the versions every release/3 host runs.
  s.add_dependency "model_driven_api", "~> 3.21"
  s.add_dependency "thecore_ui_rails_admin", "~> 3.9"
end
