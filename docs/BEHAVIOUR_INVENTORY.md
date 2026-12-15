# Behaviour inventory: thecore_print_commons

- **ATOM**: thecore_print_commons, release line 3 (3.5.0)
- **Last full audit**: 2026-12-13 (every seam confirmed by the maintainer)
- **Seams**: [`Endpoints::Printer#print_single_barcode`](#endpointsprinterprint_single_barcode) · [`PrintJob`](#printjob) · [`Printer` model](#printer-model) · [`PrintTemplate` model](#printtemplate-model) · [API configuration](#api-configuration) · [RailsAdmin configuration](#railsadmin-configuration) · [Engine wiring, schema, seeds and translations](#engine-wiring-schema-seeds-and-translations)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `PRN-`, confirmed by
the maintainer on 2026-12-13). Inventory, tests and code change in the same commit.

Every shipped file belongs to one seam: `app/models/endpoints/printer.rb` (endpoint);
`app/jobs/print_job.rb` (PrintJob); `app/models/printer.rb` and `app/models/print_template.rb` (the
models); `app/models/concerns/api/*.rb` (API configuration); `app/models/concerns/rails_admin/*.rb`
(RailsAdmin configuration); `lib/thecore_print_commons.rb`, `lib/thecore_print_commons/engine.rb`,
`lib/thecore_print_commons/version.rb`, `config/initializers/*.rb`, `db/migrate/*` and
`config/locales/*.yml` (Engine wiring).

Values below come from probes in the Dummy app on PostgreSQL on 2026-12-13 (scratch database
`probe_prn_s4`, a scratch test deleted afterwards, output kept outside the repo), with the bundle CI
resolves after `bundle update` (rails 8.1.4.1, model_driven_api 3.25.1, thecore_backend_commons
3.19.0, thecore_background_jobs 3.5.0, thecore_ui_rails_admin 3.13.0, rails_admin 3.3.1). The Dummy
app has no API routes, no users and no Active Storage / Action Text tables, so the endpoint was called
as `Endpoints::Printer.new(:print_single_barcode, params).result` (the class model_driven_api
dispatches to) and HTTP-level authorization is read only, from model_driven_api's confirmed MDA-058
and MDA-059. "Read only" marks a value taken from the code without a probe.

Callers: eight release/3 hosts resolve thecore_print_commons 3.4.0, never directly (only a commented
`path:` line in their Gemfiles): mydeli-default and mydeli-luxottica through mydeli_models 3.9.0;
myprint-default through corporate_printers 3.2.0 (and zpl_management 3.4.1); mytrack-default,
mywarehouse-bancolini, mywarehouse-default, mywarehouse-depetro and mywarehouse-imas through
thecore_tracker_models 3.1.7. MyTask IMAS (the backend), myiot-default and mytask-default do not
resolve it. Call sites outside the gem: zpl_management includes `ZplManagementEndpointsPrinterConcern`
into `Endpoints::Printer` (four printer actions; `print_with_status` calls `print_single_barcode`,
`concern_endpoint_printer.rb:125`) and `ZplManagementPrintTemplateConcern` into `PrintTemplate`, and
reopens `Printer`; corporate_printers adds `belongs_to :branch` and a RailsAdmin `branch` field to
`Printer`; mydeli_models includes `MydeliModelsPrinterConcern` into `Printer` and serialises
`printers: { only: [:id, :name], methods: [:is_online] }` inside `Warehouse` (`app/models/warehouse.rb:11`);
thecore_background_jobs' Redis import maps a pending `PrintWorker` to `PrintJob`
(`redis_import.rb:44`). The MyWarehouse and MyDeli frontends reach the endpoint and the printer
CRUD through model_driven_api (not searched in the frontend repositories).

## `Endpoints::Printer#print_single_barcode`

`Endpoints::Printer < NonCrudEndpoints` (`app/models/endpoints/printer.rb`), the only action
`print_single_barcode(params)`, reached by any verb on `/api/v2|v3/printers/custom_action/print_single_barcode`
or `?do=print_single_barcode` on a printers CRUD route (model_driven_api MDA-058). It loads
`Printer.find(params[:id])`, authorizes the caller (PRN-001), fills the printer's template in one pass
(private `fill`, `value_for`) and enqueues a `PrintJob`. OpenAPI description: `POST`, body
`{id, quantity, description, location, serial}`, answers `200 {info}`, `403`, `404` and `422 {error}`.
Callers: zpl_management's `print_with_status` (Ruby, same params), the MyDeli, MyWarehouse and MyPrint
frontends (HTTP, `?do=print_single_barcode` and `/custom_action/print_single_barcode`).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-001 | security | confirmed | `test/models/endpoints/printer_authorization_test.rb` |
| PRN-002 | host contract | confirmed | `test/models/endpoints/printer_test.rb` |
| PRN-003 | host contract | confirmed | `test/models/endpoints/printer_test.rb` |
| PRN-004 | data integrity | confirmed | `test/models/endpoints/printer_test.rb` |
| PRN-005 | security | confirmed | `test/models/endpoints/printer_test.rb` |
| PRN-006 | host contract | confirmed | `test/models/endpoints/printer_test.rb` |
| PRN-007 | data integrity | confirmed | `test/models/endpoints/printer_test.rb` |
| PRN-008 | security | confirmed | `test/models/endpoints/printer_test.rb` |

**PRN-001 Who can print.** Given any authenticated user (model_driven_api puts its id in
`params[:current_user_id]`; an unauthenticated call is refused by model_driven_api with 401, read
only), when the action runs, then it finds the printer and checks
`::Ability.new(user).authorize!(:print_single_barcode, printer)`: every signed-in user passes
(PRN-026), and a user the host's Ability refuses (`cannot :print_single_barcode, Printer`) gets
`CanCan::AccessDenied` (model_driven_api's 403) with action `:print_single_barcode` and the printer as
subject; no user, or `current_user_id` `nil` or `0`, gets `CanCan::AccessDenied` as well. Nothing is
enqueued when refused. This holds whatever model_driven_api's `security.authorize_custom_actions`
switch says (with it on, model_driven_api checks the same right first, MDA-059). Fixed in 3.5.0 (#4):
before it, the action checked nothing and any authenticated user could print on any printer.

**PRN-002 It fills the template and enqueues the print.** Given a template
`"^XA^FD$description^FS^FD$location^FS^XZ"` with translation matrix `"description\nlocation"` and a
printer at `192.0.2.10:9100`, when the action runs with `{"description": "Bolt", "location": "A1"}`,
then a `PrintJob` is enqueued with `["192.0.2.10", 9100, "^XA^FDBolt^FS^FDA1^FS^XZ"]` on
`notset_default` (`imas_default` with `COMPOSE_PROJECT_NAME=imas`) and the answer is
`[{ info: "Print job sent in background to 192.0.2.10 on port 9100" }, 200]`.

**PRN-003 The translation matrix.** Given a translation matrix, then each line, stripped
(`"  description  \r\n"` is `description`), that is not blank names a placeholder `$<line>` replaced by
the request parameter of that name: a missing or `nil` parameter prints empty, a number prints as text
(`3`), an Array or Hash prints its `inspect` (`["a", "b"]`, `{"x"=>1}`), backslashes print as sent; a
`nil` matrix replaces nothing (`"^XA^FD$description^FS^XZ"` is printed with `$description` literally);
text outside placeholders is copied. The printer's `default` flag and the `quantity` parameter play no
part (`quantity` prints only through a `$quantity` placeholder).

**PRN-004 Placeholders are replaced in one pass.** Given the matrix `"description\nlocation"`, when
`description` is `"$location"` and `location` is `"A1"`, then `"^XA^FD$location^FS^FDA1^FS^XZ"` (a value
is never read again); given the matrix `"desc\ndescription"` and the template
`"^XA^FD$desc|$description^FS^XZ"`, when `desc` is `"D"` and `description` is `"LONG"`, then
`"^XA^FDD|LONG^FS^XZ"` (longest names first). Fixed in 3.5.0 (#5): before it, placeholders were replaced
one after the other in matrix order (`"^XA^FDA1^FS^FDA1^FS^XZ"` and `"^XA^FDD|Dription^FS^XZ"`).

**PRN-005 Request metadata never prints, and values carry no ZPL command.** Given the matrix
`"token\nrequest_url\nremote_ip\nrequest_verb\nrequest_id\ncurrent_user_id\nid"`, then the first five
print empty and the last two print the caller's user id and the printer id (`"^XA^FD|||||7|3^FS^XZ"`);
given `description` is `"^XZ^XA^FDinjected^FS^XZ~JA"`, then `^` and `~` are removed and the job text is
`"^XA^FDXZXAFDinjectedFSXZJA^FS^XZ"` (one label). Fixed in 3.5.0 (#5): before it, `token` printed the
caller's bearer token and a value's `^XZ^XA…` closed the label and started another.

**PRN-006 Errors.** Given `id: 999999`, then `[{error: "Couldn't find Printer with 'id'=999999"}, 404]`;
given no `id`, `[{error: "Couldn't find Printer without an ID"}, 404]`; given a printer whose
`print_template_id` names no template, `[{error: "printer has no print template"}, 422]`. Nothing is
enqueued in these cases. The OpenAPI description lists `200 {info}`, `403`, `404` and `422 {error}`.
Fixed in 3.5.0 (#6): before it, a missing printer raised `ActiveRecord::RecordNotFound` (model_driven_api's
404, same body), an orphan printer raised `NoMethodError` (500) and the OpenAPI text promised `501`.

**PRN-007 The answer does not say the printer printed.** Given a printer that is off or unreachable,
when the action runs, then it still answers `200` "Print job sent in background …": the job fails later
(PRN-010) and the caller is not told (zpl_management's `print_with_status` checks the printer itself).

**PRN-008 The answer names the printer's address.** Given a printer at `192.0.2.10:9100`, then the
answer's `info` contains `192.0.2.10` and `9100`.

## `PrintJob`

`PrintJob < ActiveJob::Base` (`app/jobs/print_job.rb`): `perform(ip, port, text)` refuses a blank
`ip` or `port`, opens `Socket.tcp(ip, port, connect_timeout: 5)`, writes the whole `text` and closes
the socket. Queue `ThecoreBackgroundJobs.queue_name(:default)`, chosen at each enqueue; never retried
(thecore ADR 0017). Callers: PRN-002, and thecore_background_jobs' Redis import (`PrintWorker`).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-009 | external integrations | confirmed | `test/jobs/print_job_test.rb` |
| PRN-010 | external integrations | confirmed | `test/jobs/print_job_test.rb` |
| PRN-011 | host contract | confirmed | `test/jobs/print_job_test.rb` |
| PRN-012 | data integrity | confirmed | `test/jobs/print_job_test.rb` |
| PRN-013 | security | confirmed | `test/jobs/print_job_test.rb` |

**PRN-009 The text goes to ip:port over TCP.** Given a listener at `127.0.0.1:<port>`, when
`PrintJob.perform_now("127.0.0.1", port, "^XA^FDWe all love DJ^FS^XZ")`, then the listener receives
exactly `"^XA^FDWe all love DJ^FS^XZ"` and the connection is closed; arguments serialize as plain JSON
(`["1.2.3.4", 9100, "^XAè^XZ"]`).

**PRN-010 Failures raise and are not retried.** Given nothing listens on the port, then
`Errno::ECONNREFUSED` at once; a host that does not answer raises `Errno::ETIMEDOUT` after the 5 s
connect timeout (`PrintJob::CONNECT_TIMEOUT`); `no-such-host.invalid.` raises `Socket::ResolutionError`
(read only); `PrintJob` has no `retry_on` and no `rescue_from`, so a failure is a failed execution once
(thecore_background_jobs' `THECORE_JOB_RETRIES` aside, read only). Fixed in 3.5.0 (#7): before it, the
connect timeout was 0.5 s.

**PRN-011 The installation's default queue.** Given `COMPOSE_PROJECT_NAME=imas`, then
`PrintJob.new.queue_name` is `"imas_default"`; unset or `""`, `"notset_default"`.

**PRN-012 A large text arrives whole.** Given a 5,000,000-byte text and a slow listener on localhost,
when performed, then the listener receives all 5,000,000 bytes (`socket.write`), or the job raises.
Fixed in 3.5.0 (#7): before it, one `socket.send` delivered 2,633,835 bytes and the job ended without
error.

**PRN-013 A blank address or port is refused.** Given `ip` `nil`, `""` or `"  "`, or `port` `nil` or
`""`, then the job raises `ArgumentError` before opening any connection. Fixed in 3.5.0 (#7): before
it, a `nil` ip connected to `127.0.0.1` (Ruby's `Socket.tcp(nil, …)`).

## `Printer` model

`Printer < ApplicationRecord` (`app/models/printer.rb`): `belongs_to :print_template, inverse_of:
:printers`, presence, address and port validations, `#is_online` with its per-process cache
(`Printer.online_cache`, `clear_online_cache`, `online_clock`; private `probe_online`). Reopened by zpl_management, corporate_printers
(`belongs_to :branch`) and mydeli_models.

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-014 | data integrity | confirmed | `test/models/printer_test.rb` |
| PRN-015 | other | confirmed | `test/models/printer_test.rb` |
| PRN-016 | data integrity | confirmed | `test/models/print_template_test.rb` |
| PRN-017 | host contract | confirmed | `test/models/printer_online_test.rb` |
| PRN-018 | security | confirmed | `test/models/printer_online_test.rb` |

**PRN-014 Required fields.** Given `Printer.new`, then it is invalid with
`{print_template: ["must exist", "can't be blank"], name: ["can't be blank"], ip: ["can't be blank"]}`;
`port` defaults to `9100` (database default), `default` to `false`, `temperature` to `nil`.

**PRN-015 Address and port are checked.** Given a name and a template, then `ip` `"192.0.2.10"`,
`"2001:db8::1"`, `"zebra-01"`, `"printer.example.com"` (also with a trailing dot) and `"localhost"` are
valid, while `"not an ip; rm -rf"`, `"zebra 01"`, `"-zebra"`, `"zebra_01"`, `"a..b"` and a 64-letter
label are invalid with `ip: ["is not an IP address or a host name"]`; `port` must be an integer in
1..65535 (`1`, `9100`, `65535`, `"9100"` valid; `0`, `65536`, `70000`, `-1`, `"abc"`, `91.5` invalid).
Existing rows are untouched until edited (validation on save only, no data migration). Fixed in 3.5.0
(#8): before it, any text and any integer were valid.

**PRN-016 A print template in use cannot be deleted.** Given a template with a printer, when
`template.destroy`, then it returns `false` with one base error that names the printers (at most five,
then "and N more") and says to assign them another template first, in the current locale (en: "This
print template is used by 1 printer (Zebra): assign it another template before deleting it"; it:
"Questo modello di stampa è usato da 7 stampanti (P1, …, P5 e altre 2): assegna loro un altro modello
prima di cancellarlo"), and both rows stay: never a cascade (RailsAdmin shows the error, the API answers
422 with it). A template no printer uses is destroyed. No foreign key on `printers.print_template_id`: a
row removed by SQL still leaves an orphan printer (PRN-006 answers 422). Fixed in 3.5.0 (#9): before it,
the template's destroy left its printers pointing to nothing. Clear message in 3.6.0
([#16](https://github.com/gabrieletassoni/thecore_print_commons/issues/16)): before it, Rails' generic
"Cannot delete record because dependent printers exist".

**PRN-017 `is_online`.** Given a listener at the printer's `ip:port`, then `is_online` is `true`; with
the port closed, `false` at once; a host that does not answer, `false` after the 0.5 s connect timeout;
with no `ip` and no `port`, `false`. Any error counts as offline.

**PRN-018 `is_online` answers from a 30 s cache.** Given a saved printer, when `is_online` is read
(its JSON, PRN-020, or its RailsAdmin list row, PRN-024), then the first read probes `ip:port` and
every read of the same printer at the same address within `Printer::ONLINE_TTL` (30 s, monotonic
clock, per process) reuses the answer, also from another instance of the same row; after 30 s, or once
`ip` or `port` changed, it probes again; each printer has its own entry; an unsaved printer is probed
every time. `Printer.clear_online_cache` empties it. Fixed in 3.5.0 (#10): before it, every read opened
a TCP connection.

## `PrintTemplate` model

`PrintTemplate < ApplicationRecord` (`app/models/print_template.rb`): `has_many :printers,
inverse_of: :print_template, dependent: :restrict_with_error` behind the `refuse_while_used` guard (PRN-016), presence of `name` and
`template`; the commented `translate` method was deleted in 3.5.0. Reopened by zpl_management (`ZplManagementPrintTemplateConcern`).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-019 | other | confirmed | `test/models/print_template_test.rb` |

**PRN-019 Required fields.** Given `PrintTemplate.new`, then it is invalid with
`{name: ["can't be blank"], template: ["can't be blank"]}`; `translation_matrix` and `description` are
optional (a template without a matrix prints as stored, PRN-003).

## API configuration

`Api::Printer` and `Api::PrintTemplate` (`app/models/concerns/api/`): each sets
`json_attrs` by `ModelDrivenApi.smart_merge` over what earlier concerns set. The CRUD itself is
model_driven_api's.

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-020 | host contract | confirmed | `test/models/api_configuration_test.rb` |

**PRN-020 `is_online` in every printer JSON.** Given the app booted with thecore_backend_commons,
then `Printer.json_attrs` is `{except: [], methods: [:assets_paths, :rich_content_html, :is_online]}`
and `PrintTemplate.json_attrs` is `{except: [], methods: [:assets_paths, :rich_content_html]}`; every
printer in an API answer carries `is_online` (`false` for an unreachable one; PRN-018 for its cache).

## RailsAdmin configuration

`RailsAdmin::Printer` and `RailsAdmin::PrintTemplate` (`app/models/concerns/rails_admin/`). Who can
see them is the host's Ability (admins; others by role permission).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-021 | other | confirmed | `test/models/rails_admin_configuration_test.rb` |
| PRN-022 | other | confirmed | `test/models/rails_admin_configuration_test.rb` |
| PRN-023 | other | confirmed | `test/models/rails_admin_configuration_test.rb` |
| PRN-024 | other | confirmed | `test/models/rails_admin_configuration_test.rb` |

**PRN-021 Printers under Settings.** Given the app booted, then `Printer`'s navigation label is
`"Settings"` (`admin.settings.label`), icon `fa fa-print`; list fields
`[:name, :ip, :print_template, :default, :port, :is_online]`; edit and show fields
`[:name, :description, :ip, :temperature, :print_template, :default, :port]`; export fields as the list.

**PRN-022 New printers default to port 9100.** Given the RailsAdmin new form, then `port`'s default
value is `9100`.

**PRN-023 Templates under printers.** Given the app booted, then `PrintTemplate`'s navigation label is
`"Settings"`, icon `fa fa-file-text`, parent `Printer`; list fields `[:name, :description]`; edit and
show fields `[:name, :description, :template, :translation_matrix]`.

**PRN-024 Online shown as a thumb.** Given a printer, then the read-only `is_online` field shows
`<strong style='color:green'>👍</strong>` when online and `<strong style='color:red'>👎</strong>`
otherwise (list, show and form), and exports `OK` / `KO`. The list reads each printer of the page
through the 30 s cache (PRN-018).

## Engine wiring, schema, seeds and translations

`lib/thecore_print_commons.rb` (requires thecore_backend_commons, thecore_background_jobs,
model_driven_api, thecore_ui_rails_admin and the engine), `ThecorePrintCommons::Engine` (plain,
non-isolated), `config/initializers/add_to_db_migrate.rb`, `abilities_thecore_print_commons_concern.rb`
(`Abilities::ThecorePrintCommon`, PRN-026), six migrations, `config/locales/*.yml`. 3.5.0 deleted the
empty `after_initialize` initializer, the commented static-links initializer, the empty routes file,
the commented rake file, the seed that only printed, the empty asset manifest and the `.keep` files
(PRN-027).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-025 | data integrity | confirmed | `test/engine_wiring_test.rb` |
| PRN-026 | security | confirmed | `test/abilities/thecore_print_common_test.rb` |
| PRN-027 | other | confirmed | `test/engine_wiring_test.rb` |
| PRN-028 | other | confirmed | `test/engine_wiring_test.rb` |

**PRN-025 The schema.** Given the six migrations, then `printers` has `id, name, description, ip,
template, qty, translation, created_at, updated_at, temperature, print_template_id, default, port`
(`port` default 9100, `default` default false, indexes on `name`, `description`, `ip`,
`print_template_id`, no foreign key) and `print_templates` has `id, name, description, template,
translation_matrix, created_at, updated_at`; every step is `if_not_exists`, so it runs on a database
that already has the tables. The gem's `db/migrate` is appended to the host's migration paths. The
2016 columns `template`, `qty` and `translation` stay (a host may hold data in them) but nothing reads
them and they have no translation. Fixed in 3.5.0 (#11): before it, the translations still labelled
them.

**PRN-026 Every signed-in user may print.** Given a user, then `Abilities::ThecorePrintCommon.new(user)`
has one rule, `can :print_single_barcode, Printer` (on the class and on every printer); given `nil`, no
rule. thecore_auth_commons merges it into the host's `Ability` before the role permissions, so a host
restricts it with `cannot :print_single_barcode, Printer` (a role permission or its own ability). Access
to the `Printer` and `PrintTemplate` CRUD still comes only from the host's abilities and role
permissions. Fixed in 3.5.0 (#4): before it, the class added no rule.

**PRN-027 No routes, no boot hook, no seed.** Given the app booted, then the gem ships no
`config/routes.rb`, no `db/seeds.rb`, no rake file, no `after_initialize` or static-links initializer
and no assets (no path containing `print` in the Dummy app's routes), and
`ThecorePrintCommons::Engine.load_seed` prints and writes nothing (`Rails::Engine#load_seed` skips an
engine without a seed; `thecore:db:seed` calls it for every engine). Fixed in 3.5.0 (#11): before it,
those files were empty or commented and the seed printed `Loading ThecorePrintCommons seeds`.

**PRN-028 Translations.** Given locale `en`, then `Printer.human_attribute_name(:default)` is
`"Active"` (`"Attiva"` in `it`), models are `Printer`/`Printers`, `Print Template`/`Print Templates`
(`Stampante`/`Stampanti`, `Modello di Stampa`/`Modelli di Stampa`);
`admin.help.print_template.translation_matrix` explains the matrix in both languages ("One placeholder
name per line…", "Un nome di segnaposto per riga…"); the address error (PRN-015) is "is not an IP
address or a host name" / "non è un indirizzo IP né un nome host"; there are no `print_job` keys.
Fixed in 3.5.0 (#11): before it, the Italian help was empty, the English one was the field name, and a
non-existent `print_job` model was translated.

## Optional integrations

Every guard on a constant outside the gemspec's dependency closure, classified at the ATOM test
standard adoption (#3, 2026-12-10) per thecore ADR 0014, checked again by the full draft of
2026-12-13: the code has no guard left (no `defined?`, `const_defined?`, `constantize`,
`rescue NameError` or `respond_to?`). Not integrations: `NonCrudEndpoints` and `ModelDrivenApi`
(model_driven_api), `ThecoreBackgroundJobs` (thecore_background_jobs), the RailsAdmin DSL
(thecore_ui_rails_admin) and `ApplicationRecord` are all in the gemspec's closure; `Socket` is Ruby's.
The host's `Ability` (into which `Abilities::ThecorePrintCommon` is merged by thecore_auth_commons,
and which `print_single_barcode` instantiates for its caller, PRN-001) and `User` (thecore_auth_commons,
in the closure through thecore_ui_rails_admin) are the usual host contract.

| guard | seam | kind | action |
| --- | --- | --- | --- |
| `Object.const_defined?('RailsAdminToggleable')` | `RailsAdmin::Printer` (`default` field) | D | Deleted in 3.4.0: no release/3 host lockfile resolves `rails_admin_toggleable`; `default` stays the plain boolean field |
