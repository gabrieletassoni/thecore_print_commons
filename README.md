This is part of Thecore framework: https://github.com/gabrieletassoni/thecore/tree/release/3

## Printing in the background

`PrintJob.perform_later(ip, port, text)` sends `text` (raw ZPL) to the printer at `ip:port` over
TCP, on the installation's `<COMPOSE_PROJECT_NAME>_default` queue, never retried. It is an
ActiveJob job, run by whatever queue backend the host configures (thecore ADR 0017).
`Endpoints::Printer#print_single_barcode` fills the printer's template and enqueues it.

It replaces the native worker `PrintWorker` (removed). A pending `PrintWorker` job with
`args: [ip, port, text]` maps to `PrintJob` with the same three arguments, in the same order.

## Running tests

PostgreSQL only, never SQLite. The dummy app in `test/dummy` connects to `db:5432` as
`postgres`/`postgres` (override with `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`), creates the
database if missing and runs only this gem's migrations:

```bash
bundle install
PRINT_COMMONS_TEST_DB=thecore_print_commons_test bundle exec rake test
```
