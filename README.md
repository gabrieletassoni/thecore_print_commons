This is part of Thecore framework: https://github.com/gabrieletassoni/thecore/tree/release/3

## Printing in the background

`PrintJob.perform_later(ip, port, text)` sends `text` (raw ZPL) to the printer at `ip:port` over
TCP, on the installation's `<COMPOSE_PROJECT_NAME>_default` queue (`notset_default` without it), never retried. It is an
ActiveJob job, run by whatever queue backend the host configures (thecore ADR 0017).
`Endpoints::Printer#print_single_barcode` fills the printer's template and enqueues it.

It replaces the native worker `PrintWorker` (removed). A pending `PrintWorker` job with
`args: [ip, port, text]` maps to `PrintJob` with the same three arguments, in the same order.

## Running tests

PostgreSQL only, never SQLite, with the same conventions as the other Thecore gems. The dummy app
in `test/dummy` connects to `db:5432` as `postgres`/`postgres` (override with `PGHOST`, `PGPORT`,
`PGUSER`, `PGPASSWORD`) and uses the database named by `THECORE_PRINT_COMMONS_TEST_DB` (default
`thecore_print_commons_test`; give each parallel run its own). When `DATABASE_URL` is set, as in the
devcontainer where it points at the host app's dev database, `test/dummy/config/boot.rb` keeps only
its server and credentials and swaps in that test database. The test helper creates the database if
missing and runs this gem's migrations and thecore_settings':

```bash
bundle install
THECORE_PRINT_COMMONS_TEST_DB=thecore_print_commons_test bundle exec rake test
```

Set `JUNIT_REPORT_DIR` to also write a JUnit XML report there. CI (`.github/workflows/gempush.yml`)
runs the suite on PostgreSQL 15 on every push and pull request to `release/3`, and publishes a new
version from `release/3` only when it passes.
