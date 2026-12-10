# Changelog

## 3.4.0 - 2026-12-10

On the Thecore ATOM CI line `atom-ci/v3` (ATOM test standard, #3).

- Gemspec declares `rails >= 8.1, < 8.2` (every release/3 host already runs Rails 8.1). The Gemfile
  holds only the gemspec and the dev/test gems; `Gemfile.lock` stays untracked.
- `RailsAdmin::Printer`: the `default` field no longer switches to a `:toggle` field when
  `RailsAdminToggleable` is loaded (no release/3 host loads it); it stays the plain boolean field
  every host already showed.
- CI: lint, Dummy app tests on PostgreSQL with a coverage floor, brakeman, bundler-audit, gem SBOM
  (attached to the GitHub release) and a blocking licence gate, all from the ATOM CI line.
- Only `MIT-LICENSE` is kept (the duplicate `LICENSE` is gone). `docs/BEHAVIOUR_INVENTORY.md` and
  `CLAUDE.md` added.

## 3.3.2 - 2026-12-05

- Gemspec declares the gems the code uses instead of assuming the host brings them:
  `model_driven_api ~> 3.21` (`Api::Printer`, `Endpoints::Printer`) and `thecore_ui_rails_admin ~> 3.9`
  (RailsAdmin configuration of `Printer` and `PrintTemplate`). Every release/3 host already runs
  these versions, so nothing changes for them.

## 3.3.1 - 2026-12-05

- `Endpoints::Printer#print_single_barcode` no longer answers 500 when the template's translation
  matrix has a blank line, when a placeholder's parameter is missing (it prints empty, as a blank
  one already did) or when a parameter is a number; backslashes in a value are printed as sent
  (they were read as `gsub` back-references).
- Gemspec: `thecore_backend_commons ~> 3.15` (was `~> 3.2`, which allowed a version still setting
  the `:sidekiq` adapter that `thecore_background_jobs` 3.1+ no longer provides),
  `required_ruby_version >= 3.2`, homepage, summary and RubyGems metadata. Hosts already on Solid
  Queue (`thecore_backend_commons` 3.15+) change nothing.
- CI: tests on PostgreSQL 15 (Ruby 3.3) on every push and pull request to `release/3`; the gem is
  published only from `release/3` and only when they pass, with the JUnit report attached to its
  GitHub release.

## 3.3.0 - 2026-12-05

- `PrintJob` takes its queue from `ThecoreBackgroundJobs.queue_name(:default)` (still chosen at each
  enqueue) instead of its own copy of the rule: same `<COMPOSE_PROJECT_NAME>_default` /
  `notset_default`. `thecore_background_jobs ~> 3.2` is now a declared runtime dependency (hosts
  already had it through `thecore_backend_commons`; no cycle). Hosts: nothing to change.
- Test dummy app: `config/cable.yml` as `thecore_backend_commons:install` writes it (3.16 boots
  Solid Cable, which needs it).

## 3.2.1 - 2026-12-05

- Same code as 3.2.0, which was tagged but never reached RubyGems (its publish failed on an expired
  token, and the publish workflow skips a version whose tag exists). Install 3.2.1.

## 3.2.0 - 2026-12-04

### Changed (host code must adapt)

- `PrintWorker` (a native Sidekiq worker) is replaced by the ActiveJob job `PrintJob`, same
  arguments `(ip, port, text)`, same `<COMPOSE_PROJECT_NAME>_default` queue, still never retried
  (thecore ADR 0017, thecore_print_commons#2). Callers use `PrintJob.perform_later(ip, port, text)`
  instead of `PrintWorker.perform_async(ip, port, text)`; `Endpoints::Printer#print_single_barcode`
  already does. The socket is now closed even when sending fails.
- Without `COMPOSE_PROJECT_NAME` (unset or blank) `PrintJob` goes on `notset_default`, like
  `ThecoreBackgroundJobs.queue_name(:default)`, instead of `_default`.

### Added

- A PostgreSQL test suite with a dummy app (`bundle exec rake test`): the database is named by
  `THECORE_PRINT_COMMONS_TEST_DB`, the server by the `PG*` variables, and `DATABASE_URL` keeps only
  its server and credentials (the host's dev database is never touched).
