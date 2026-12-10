This is part of Thecore framework: https://github.com/gabrieletassoni/thecore/tree/release/3

## Printing in the background

`PrintJob.perform_later(ip, port, text)` sends `text` (raw ZPL) to the printer at `ip:port` over
TCP, on the installation's `<COMPOSE_PROJECT_NAME>_default` queue (`notset_default` without it), never retried. It is an
ActiveJob job, run by whatever queue backend the host configures (thecore ADR 0017).
`Endpoints::Printer#print_single_barcode` fills the printer's template and enqueues it.

It replaces the native worker `PrintWorker` (removed). A pending `PrintWorker` job with
`args: [ip, port, text]` maps to `PrintJob` with the same three arguments, in the same order.

## Running tests

PostgreSQL only, never SQLite, in the Dummy app `test/dummy`, which declares only this gem. It
connects to `db:5432` as `postgres`/`postgres` (override with `PGHOST`, `PGPORT`, `PGUSER`,
`PGPASSWORD`) and uses the database named by `THECORE_PRINT_COMMONS_TEST_DB` (default
`thecore_print_commons_test`; give each parallel run its own). When `DATABASE_URL` is set, as in the
devcontainer where it points at the host app's dev database, `test/dummy/config/boot.rb` keeps only
its server and credentials and swaps in that test database. The test helper runs this gem's
migrations and thecore_settings':

```bash
bundle install
(cd test/dummy && bin/rails db:create)
bundle exec rake test
```

Set `JUNIT_REPORT_DIR` to also write a JUnit XML report there.

## CI and release

`.github/workflows/gempush.yml` is a thin caller of the Thecore ATOM CI line `atom-ci/v3`: lint
(rubocop on the line's shared base, offences frozen on 2026-12-10 in `.rubocop_todo.yml`), the Dummy
app tests with the coverage floor in `.coverage-floor.yml`, brakeman and bundler-audit, the gem SBOM
and a blocking licence gate, at every push and pull request and nightly. A new version pushed to
`release/3` is published to RubyGems only when every job is green, with its SBOM attached to the
GitHub release.
