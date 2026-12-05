# Changelog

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
