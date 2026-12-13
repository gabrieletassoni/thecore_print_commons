# thecore_print_commons — AI Context

## What this is

A Rails engine of the Thecore framework for network label printers: the `Printer` and
`PrintTemplate` models, their RailsAdmin configuration (`RailsAdmin::Printer`,
`RailsAdmin::PrintTemplate`) and API configuration (`Api::Printer`, `Api::PrintTemplate`), the
custom endpoint `Endpoints::Printer#print_single_barcode` (authorizes its caller, fills the printer's
ZPL template and enqueues it), `Abilities::ThecorePrintCommon` (every signed-in user may
`print_single_barcode`) and `PrintJob`, which sends raw ZPL to `ip:port` over TCP in the background
on the installation's default queue. It depends on `thecore_backend_commons`,
`thecore_background_jobs`, `model_driven_api` and `thecore_ui_rails_admin` (gemspec). Part of the
framework documented at https://github.com/gabrieletassoni/thecore/tree/release/3.

Callers to keep working: the MyShop, MyStore and MyLabel frontends (`/api/v2/printers?do=print_single_barcode`,
`/printers/custom_action/print_single_barcode`, the printers CRUD and its `is_online` key),
zpl_management (`print_with_status` calls `print_single_barcode` with the same params), myshop_models
(`Warehouse` JSON with `printers: {methods: [:is_online]}`), corporate_printers (`Printer belongs_to
:branch`) and thecore_background_jobs' Redis import (`PrintWorker` -> `PrintJob`). The behaviour
inventory names them per seam.

## Key files

| File | Purpose |
|---|---|
| `app/models/printer.rb` | `Printer`: ip validated as an IP address or host name, port 1..65535; `#is_online` probes `ip:port` (0.5 s) and reuses the answer 30 s per printer and address (`Printer.clear_online_cache`) |
| `app/models/print_template.rb` | `PrintTemplate`: a template in use cannot be destroyed (`restrict_with_error`) |
| `app/models/endpoints/printer.rb` | `print_single_barcode`: 404/403/422, then each non-blank line of the template's translation matrix names a `$placeholder` filled in one pass from the request parameter of that name (`^`/`~` removed; `token`, `request_*`, `remote_ip` never printed) |
| `config/initializers/abilities_thecore_print_commons_concern.rb` | `Abilities::ThecorePrintCommon`: `can :print_single_barcode, Printer` for every signed-in user; a host restricts it with `cannot` |
| `app/jobs/print_job.rb` | `PrintJob.perform_later(ip, port, text)`: blank ip/port refused, 5 s connect timeout, the whole text written; queue `ThecoreBackgroundJobs.queue_name(:default)`, never retried |
| `app/models/concerns/{api,rails_admin}/` | API and RailsAdmin configuration of both models |
| `test/` | One file per seam, test names start with the inventory id (`PRN-…`) |

## Running tests

Minitest in the Dummy app `test/dummy`, on **PostgreSQL only**, never SQLite.
`test/dummy/config/database.yml` uses `PGHOST`/`PGPORT`/`PGUSER`/`PGPASSWORD` (default
`db`/`5432`/`postgres`/`postgres`); when `DATABASE_URL` is set (the devcontainer points it at the
host app's dev database), `test/dummy/config/boot.rb` keeps its server and credentials but always
uses this gem's own database (`THECORE_PRINT_COMMONS_TEST_DB` in test, default
`thecore_print_commons_test`), so the tests never touch the host's data. The test helper runs this
gem's migrations, the Dummy app's Active Storage / Action Text tables (`test/dummy/db/migrate`),
thecore_settings' and thecore_auth_commons' (users for the endpoint's authorization).

```bash
bundle install
(cd test/dummy && bin/rails db:create)
bundle exec rake test
```

## CI and release

The ATOM test standard (thecore docs/GUIDE.md section 4.2.3). `.github/workflows/gempush.yml` is
only a thin caller of the ATOM CI line `atom-ci/v3` (lint, Dummy app tests with the
`.coverage-floor.yml` floor, gem SBOM, brakeman + bundler-audit, blocking licence gate; release and
nightly), never a copy of its jobs. A version in `lib/thecore_print_commons/version.rb` with no tag
yet, pushed to `release/3`, is published to RubyGems only when every job is green, with the SBOM
and the JUnit report on the GitHub release. Lint blocks since the 2026-12-10 freeze in
`.rubocop_todo.yml`: new code adds no offence, old ones are fixed when touched, never by mass
autocorrect. Never bump the version unless a release is intended. Then, in each host app,
`bundle update thecore_print_commons --conservative` and commit `Gemfile.lock` together with the
moved submodule pointer.

Behaviour inventory: `docs/BEHAVIOUR_INVENTORY.md` (thecore ADR 0013); its Optional integrations
section classifies every guard on a constant outside the gemspec's closure (ADR 0014).

## Security scanning

The ATOM CI line's brakeman and bundler-audit block (see CI and release). The rest is configured
in the GitHub repository settings, not in files:

- **CodeQL** default setup (Ruby, the Actions workflows, and JavaScript/TypeScript where the gem
  ships any): on every push to `release/3`, on pull requests and weekly. Findings: Security → Code
  scanning. They never block a release: GitHub notifies the owner. When one needs work, open a
  GitHub issue (see Agent skills).
- **Secret scanning with push protection**: a push containing a recognised secret is rejected. If
  it fires on a real secret, remove it from the commit and rotate the secret; never bypass it.
- **Dependabot alerts and security updates**, but no `dependabot.yml`, so no routine version-bump
  pull requests. This gem commits no `Gemfile.lock`, so Dependabot only sees the gemspec and the
  workflow Actions: CVEs in the resolved Ruby dependencies are caught by the ATOM CI line's
  bundler-audit (blocking at release and nightly) and in the host apps' pipelines.

## Agent skills

### Issue tracker

Tasks, issues, bugs, tickets and specs for this repository live **only** in its GitHub Issues
(`gabrieletassoni/thecore_print_commons`), handled with the `gh` CLI. See `docs/agents/issue-tracker.md`.

**Mandatory rule.** Whenever a skill or development work creates, reads, updates, comments on,
assigns, blocks or closes a task, issue, bug, ticket or spec (for example /to-tickets, /to-spec,
/triage, /wayfinder, /implement, /diagnosing-bugs, /code-review, closing a piece of work, a bug found
during a session), do it in this repository's GitHub Issues following `docs/agents/issue-tracker.md`.
Never use private tracker, `.scratch/` or local Markdown files as a tracker: private tracker is only for the repositories
on Bancolini's GitLab. `#123` means a GitHub issue number of this repository. If `gh` doesn't work,
stop and say so instead of falling back to another tracker.

### Triage labels

The five canonical triage roles map to GitHub labels with the same name (`needs-triage`,
`needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root, created lazily when the first
term or decision is resolved. See `docs/agents/domain.md`.

### Skills

Matt Pocock's skills come from the `mattpocock-skills` Claude Code plugin installed on the
developer's **host** (`claude plugins install mattpocock-skills`, official marketplace), never
vendored here: no `.agents/skills/`, `.claude/commands/` or `skills-lock.json`. Its `ask-matt` skill
maps how the skills connect.
