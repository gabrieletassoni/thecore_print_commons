# Behaviour inventory: thecore_print_commons

- **ATOM**: thecore_print_commons, release line 3 (3.4.0)
- **Last full audit**: none (full draft 2026-12-13, Phase B of thecore#43; to confirm)
- **Seams**: [`Endpoints::Printer#print_single_barcode`](#endpointsprinterprint_single_barcode) · [`PrintJob`](#printjob) · [`Printer` model](#printer-model) · [`PrintTemplate` model](#printtemplate-model) · [API configuration](#api-configuration) · [RailsAdmin configuration](#railsadmin-configuration) · [Engine wiring, schema, seeds and translations](#engine-wiring-schema-seeds-and-translations)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `PRN-`, picked
at the adoption and used from this first draft: to confirm). Inventory, tests and code change in the same commit.

Every shipped file belongs to one seam: `app/models/endpoints/printer.rb` (endpoint);
`app/jobs/print_job.rb` (PrintJob); `app/models/printer.rb` and `app/models/print_template.rb` (the
models); `app/models/concerns/api/*.rb` (API configuration); `app/models/concerns/rails_admin/*.rb`
(RailsAdmin configuration); `lib/thecore_print_commons.rb`, `lib/thecore_print_commons/engine.rb`,
`lib/thecore_print_commons/version.rb`, the commented rake file, `config/routes.rb` (empty),
`config/initializers/*.rb`, `db/migrate/*`, `db/seeds.rb`, `config/locales/*.yml`,
`app/assets/config/thecore_print_commons_manifest.js` and the `.keep` files (Engine wiring).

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
`Printer.find(params[:id])`, fills the printer's template and enqueues a `PrintJob`. OpenAPI
description: `POST`, body `{id, quantity, description, location, serial}`, answers `200 {info}` and
`501 {error}`. Callers: zpl_management's `print_with_status` (Ruby), the frontends (HTTP).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-001 | security | proposed | none (read only: model_driven_api MDA-059) |
| PRN-002 | host contract | proposed | existing, not id-named: `test/models/endpoints/printer_test.rb` |
| PRN-003 | host contract | proposed | existing, not id-named: `test/models/endpoints/printer_test.rb` |
| PRN-004 | data integrity | proposed | none |
| PRN-005 | security | proposed | none |
| PRN-006 | host contract | proposed | none |
| PRN-007 | data integrity | proposed | none |
| PRN-008 | security | proposed | none |

**Open questions**

1. PRN-001, with model_driven_api's `security.authorize_custom_actions` off (the default, and no
   release/3 host turns it on), any authenticated API user can make any printer print anything, by id,
   with no CanCan check: `Printer.find` is not scoped, and the endpoint does not authorize itself.
   Options: (a) keep, relying on the switch; **(b) ★ recommended**: the action authorizes itself with
   `authorize! :print_single_barcode, printer` (on the host's Ability for `params[:current_user_id]`),
   and the gem's `Abilities::ThecorePrintCommon` grants `can :print_single_barcode, Printer` to every
   signed-in user, so today's callers keep working and a host can restrict it with a `cannot`;
   (c) require `can :read, printer` (a user who can see the printer can print on it).
2. PRN-004, placeholders are replaced one after the other, so a value can contain a later placeholder
   (`description = "$location"` prints the location twice) and a placeholder that is the prefix of
   another one breaks it (`desc` before `description` turns `$description` into `Dription`). Options:
   (a) keep; **(b) ★ recommended**: replace all placeholders in one pass (one `gsub` with a regexp of
   the names, longest first), so values are never re-read and prefixes never collide (same output for
   every template without these cases); (c) document the order rule only.
3. PRN-005, any request parameter can fill a placeholder, including those model_driven_api adds:
   a matrix line `token` prints the caller's bearer JWT on the label, `current_user_id`, `remote_ip` and
   `request_url` print theirs. Options: (a) keep; **(b) ★ recommended**: never fill a placeholder from
   `token`, `request_url`, `remote_ip`, `request_verb`, `request_id` (empty instead), keeping
   `current_user_id` and `id`; (c) fill only the five names of the OpenAPI body.
4. PRN-005, values are inserted as they are into raw ZPL, so a value with `^XZ^XA…` closes the label
   and starts a new one (ZPL injection: any command the printer accepts, including configuration).
   Options: (a) keep (the values come from signed-in operators); **(b) ★ recommended**: drop `^` and `~`
   (the ZPL command prefixes) from values; (c) replace them with `_` and log.
5. PRN-006, an unknown or missing `id` raises `ActiveRecord::RecordNotFound` (model_driven_api's
   answer for it), and a printer whose template was deleted raises `NoMethodError` (500, PRN-016). The
   OpenAPI text promises `501 {error}`, never sent. Options: (a) keep; **(b) ★ recommended**: answer
   `404 {"error": …}` for a missing printer and `422 {"error": "printer has no print template"}` for an
   orphan, and fix the OpenAPI description; (c) only fix the OpenAPI description.
6. PRN-008, the answer tells the caller the printer's address and port
   (`"Print job sent in background to 192.0.2.10 on port 9100"`). Options: **(a) ★ recommended**: keep
   (anyone who can print can usually read the printer, and the frontends may show it); (b) answer only
   `"Print job sent in background"`.

**PRN-001 Who can print.** Given a host with model_driven_api's `security.authorize_custom_actions`
unset (the default), when any authenticated user calls
`POST /api/v2/printers/custom_action/print_single_barcode` with `{"id": 3}`, then the action runs with
no CanCan check (read only, MDA-059); with the switch on, the user needs
`can :print_single_barcode, Printer` (403 otherwise); with `?do=print_single_barcode` on
`GET /api/v2/printers`, `can :index, Printer` is checked first. An unauthenticated call is refused by
model_driven_api (401, read only). The action itself checks nothing.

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

**PRN-004 Placeholders are replaced in matrix order.** Given the matrix `"description\nlocation"`,
when `description` is `"$location"` and `location` is `"A1"`, then `"^XA^FDA1^FS^FDA1^FS^XZ"`; given the
matrix `"desc\ndescription"` and the template `"^XA^FD$desc|$description^FS^XZ"`, when `desc` is `"D"`
and `description` is `"LONG"`, then `"^XA^FDD|Dription^FS^XZ"`. Open question 2.

**PRN-005 Any parameter fills a placeholder, and values are raw ZPL.** Given the matrix
`"token\ncurrent_user_id\nid"`, then the label prints the request's bearer token, the caller's user id
and the printer id (`"^XA^FDeyJ.secret|7|3^FS^XZ"` in the probe); given `description` is
`"^XZ^XA^FDinjected^FS^XZ"`, then the job text is `"^XA^FD^XZ^XA^FDinjected^FS^XZ^FS^FD^FS^XZ"` (a
second label). Open questions 3 and 4.

**PRN-006 Errors.** Given no `id`, then `ActiveRecord::RecordNotFound` ("Couldn't find Printer without
an ID"); given `id: 999999`, then `ActiveRecord::RecordNotFound`; given a printer whose
`print_template_id` names a deleted template, then `NoMethodError`
(`undefined method 'translation_matrix' for nil`). Nothing is enqueued in these cases. Open question 5.

**PRN-007 The answer does not say the printer printed.** Given a printer that is off or unreachable,
when the action runs, then it still answers `200` "Print job sent in background …": the job fails later
(PRN-010) and the caller is not told (zpl_management's `print_with_status` checks the printer itself).

**PRN-008 The answer names the printer's address.** Given a printer at `192.0.2.10:9100`, then the
answer's `info` contains `192.0.2.10` and `9100`. Open question 6.

## `PrintJob`

`PrintJob < ActiveJob::Base` (`app/jobs/print_job.rb`): `perform(ip, port, text)` opens
`Socket.tcp(ip, port, connect_timeout: 0.5)`, sends `text` with one `socket.send(text, 0)` and closes
the socket. Queue `ThecoreBackgroundJobs.queue_name(:default)`, chosen at each enqueue; never retried
(thecore ADR 0017). Callers: PRN-002, and thecore_background_jobs' Redis import (`PrintWorker`).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-009 | external integrations | proposed | existing, not id-named: `test/jobs/print_job_test.rb` |
| PRN-010 | external integrations | proposed | none |
| PRN-011 | host contract | proposed | existing, not id-named: `test/jobs/print_job_test.rb` |
| PRN-012 | data integrity | proposed | none |
| PRN-013 | security | proposed | none |

**Open questions**

1. PRN-012, one `send` call is not a full write: a 5,000,000-byte text reached the listener as
   2,633,835 bytes (the bytes `send` accepted), the rest silently dropped, the job reporting success.
   A label with large graphics (`^GF`) to a slow printer can be cut short much sooner. Options:
   (a) keep; **(b) ★ recommended**: `socket.write(text)` (writes everything or raises), same protocol
   for the printer.
2. PRN-010, a failed print (refused, timeout, unknown name) only leaves a failed Solid Queue job; the
   connect timeout is 0.5 s, short for a printer waking from sleep. Options: (a) keep;
   **(b) ★ recommended**: keep "never retried", but raise the connect timeout to 5 s (the tcp_debug
   probe's), so a sleeping printer still prints; (c) let the host configure it (`THECORE_PRINT_TIMEOUT`).
3. PRN-013, `ip` `nil` connects to `127.0.0.1` (Ruby's `Socket.tcp(nil, …)`), so a job with no address
   sends the label to a service on the server itself. Options: **(a) ★ recommended**: raise
   `ArgumentError` for a blank `ip` or `port` before connecting; (b) keep (Printer validates `ip`).

**PRN-009 The text goes to ip:port over TCP.** Given a listener at `127.0.0.1:<port>`, when
`PrintJob.perform_now("127.0.0.1", port, "^XA^FDWe all love DJ^FS^XZ")`, then the listener receives
exactly `"^XA^FDWe all love DJ^FS^XZ"` and the connection is closed; arguments serialize as plain JSON
(`["1.2.3.4", 9100, "^XAè^XZ"]`).

**PRN-010 Failures raise and are not retried.** Given nothing listens on `127.0.0.1:1`, then
`Errno::ECONNREFUSED` at once; `10.255.255.1:9100` raises `Errno::ETIMEDOUT` ("user specified timeout")
after 0.5 s; `no-such-host.invalid.` raises `Socket::ResolutionError`; `PrintJob` has no `retry_on`
and no `rescue_from`, so a failure is a failed execution once (thecore_background_jobs'
`THECORE_JOB_RETRIES` aside, read only). Open question 2.

**PRN-011 The installation's default queue.** Given `COMPOSE_PROJECT_NAME=imas`, then
`PrintJob.new.queue_name` is `"imas_default"`; unset or `""`, `"notset_default"`.

**PRN-012 A large text can be cut short.** Given a 5,000,000-byte text and a listener on localhost,
when performed, then the listener receives 2,633,835 bytes (three runs alike) and the job ends without
error. Open question 1.

**PRN-013 A blank address means localhost.** Given `ip` `nil` and port `9100`, then the job connects
to `127.0.0.1:9100` (`Errno::ECONNREFUSED … for 127.0.0.1:9100` in the probe); `port` `nil` connects to
`127.0.0.1` with no port and is refused. Open question 3.

## `Printer` model

`Printer < ApplicationRecord` (`app/models/printer.rb`): `belongs_to :print_template, inverse_of:
:printers`, presence validations, `#is_online`. Reopened by zpl_management, corporate_printers
(`belongs_to :branch`) and mydeli_models.

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-014 | data integrity | proposed | none |
| PRN-015 | other | proposed | none |
| PRN-016 | data integrity | proposed | none |
| PRN-017 | host contract | proposed | none |
| PRN-018 | security | proposed | none |

**Open questions**

1. PRN-015, `ip` and `port` are free text and any integer: `"not an ip; rm -rf"` and `70000` are valid.
   Options: (a) keep (no shell ever sees them); **(b) ★ recommended**: `port` an integer in 1..65535 and
   `ip` a host name or IP address (no spaces), so a typo is caught at save; existing rows untouched
   until edited.
2. PRN-016, deleting a print template leaves its printers pointing to it (no foreign key, no
   `dependent:`), and those printers can no longer print (PRN-006) or be saved. Options: (a) keep;
   **(b) ★ recommended**: `has_many :printers, dependent: :restrict_with_error`, so a template in use
   cannot be deleted (RailsAdmin shows the error); (c) a foreign key in a migration as well.
3. PRN-018, `is_online` opens a TCP connection from the server each time it is read: every API index
   or show of printers, every `Warehouse` serialised by mydeli_models and every RailsAdmin list row
   (PRN-020, PRN-024) costs up to 0.5 s per offline printer, and a user who can create printers can make
   the server probe any host and port (blind port scan). Options: (a) keep; **(b) ★ recommended**: keep
   the method and its JSON key (the frontends read it), but answer from a short cache (e.g. 30 s per
   printer) so a list costs one probe per printer per period; (c) remove it from `json_attrs` (breaks the
   frontends that show it).

**PRN-014 Required fields.** Given `Printer.new`, then it is invalid with
`{print_template: ["must exist", "can't be blank"], name: ["can't be blank"], ip: ["can't be blank"]}`;
`port` defaults to `9100` (database default), `default` to `false`, `temperature` to `nil`.

**PRN-015 Address and port are not checked.** Given `ip: "not an ip; rm -rf"` and `port: 70000`
with a name and a template, then the printer is valid. Open question 1.

**PRN-016 A printer whose template is gone.** Given a printer whose template row was deleted, then
`Printer.find(id).valid?` is `false` (the template must exist) and printing raises (PRN-006); the
template's destroy is not prevented (no `dependent:`, no foreign key on `printers.print_template_id`).
Open question 2.

**PRN-017 `is_online`.** Given a listener at the printer's `ip:port`, then `is_online` is `true`; with
the port closed, `false` at once; with `10.255.255.1:9100`, `false` after 0.5 s; with no `ip` and no
`port`, `false`. Any error counts as offline.

**PRN-018 Reading `is_online` probes the network.** Given a printer, when its JSON is rendered with
`json_attrs` (PRN-020) or its RailsAdmin list row is shown, then the server opens a TCP connection to
`ip:port` for that printer, one after the other. Open question 3.

## `PrintTemplate` model

`PrintTemplate < ApplicationRecord` (`app/models/print_template.rb`): `has_many :printers,
inverse_of: :print_template`, presence of `name` and `template`; the commented `translate` method is
dead text. Reopened by zpl_management (`ZplManagementPrintTemplateConcern`).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-019 | other | proposed | none |

**PRN-019 Required fields.** Given `PrintTemplate.new`, then it is invalid with
`{name: ["can't be blank"], template: ["can't be blank"]}`; `translation_matrix` and `description` are
optional (a template without a matrix prints as stored, PRN-003).

## API configuration

`Api::Printer` and `Api::PrintTemplate` (`app/models/concerns/api/`): each sets
`json_attrs` by `ModelDrivenApi.smart_merge` over what earlier concerns set. The CRUD itself is
model_driven_api's.

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-020 | host contract | proposed | none |

**PRN-020 `is_online` in every printer JSON.** Given the app booted with thecore_backend_commons,
then `Printer.json_attrs` is `{except: [], methods: [:assets_paths, :rich_content_html, :is_online]}`
and `PrintTemplate.json_attrs` is `{except: [], methods: [:assets_paths, :rich_content_html]}`; every
printer in an API answer carries `is_online` (PRN-018).

## RailsAdmin configuration

`RailsAdmin::Printer` and `RailsAdmin::PrintTemplate` (`app/models/concerns/rails_admin/`). Who can
see them is the host's Ability (admins; others by role permission).

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-021 | other | proposed | none |
| PRN-022 | other | proposed | none |
| PRN-023 | other | proposed | none |
| PRN-024 | other | proposed | none |

**PRN-021 Printers under Settings.** Given the app booted, then `Printer`'s navigation label is
`"Settings"` (`admin.settings.label`), icon `fa fa-print`; list fields
`[:name, :ip, :print_template, :default, :port, :is_online]`; edit and show fields
`[:name, :description, :ip, :temperature, :print_template, :default, :port]`; export fields as the list.

**PRN-022 New printers default to port 9100.** Given the RailsAdmin new form, then `port`'s default
value is `9100`.

**PRN-023 Templates under printers.** Given the app booted, then `PrintTemplate`'s navigation label is
`"Settings"`, icon `fa fa-file-text`, parent `Printer`; list fields `[:name, :description]`; edit and
show fields `[:name, :description, :template, :translation_matrix]`.

**PRN-024 Online shown as a thumb.** Given a printer, then the read-only `is_online` field shows a
green `👍` when online and a red `👎` otherwise (list and show), and exports `OK` / `KO` (read only for
the HTML). The list probes each printer of the page (PRN-018).

## Engine wiring, schema, seeds and translations

`lib/thecore_print_commons.rb` (requires thecore_backend_commons, thecore_background_jobs,
model_driven_api, thecore_ui_rails_admin and the engine), `ThecorePrintCommons::Engine` (plain,
non-isolated), `config/initializers/add_to_db_migrate.rb`, `abilities_thecore_print_commons_concern.rb`
(`Abilities::ThecorePrintCommon`, empty), `after_initialize_for_thecore_print_commons.rb` (empty
block), `thecore_print_commons_static_links.rb` (all commented), `config/routes.rb` (draws nothing),
six migrations, `db/seeds.rb`, `config/locales/*.yml`.

| id | risk | status | test |
| --- | --- | --- | --- |
| PRN-025 | data integrity | proposed | none |
| PRN-026 | security | proposed | none |
| PRN-027 | other | proposed | none |
| PRN-028 | other | proposed | none |

**Open questions**

1. PRN-025, `printers` keeps the 2016 columns `template`, `qty` and `translation`, which no code
   reads (the template moved to `print_templates`), and the translations still label them. Options:
   (a) keep; **(b) ★ recommended**: keep the columns (a host may hold data in them) and drop them from
   the translations only; (c) a migration that drops them after checking every installation has them
   empty.
2. PRN-027, the empty `after_initialize` block, the commented static-links initializer, the empty
   routes file and the seed that only prints `Loading ThecorePrintCommons seeds`. Options:
   **(a) ★ recommended**: delete the empty and commented files, keep the seed only if the seed runner
   needs the file; (b) keep as templates.
3. PRN-028, translations: the Italian `admin.help.print_template.translation_matrix` is empty (the
   English one is the field name), and `print_job` model and attributes are translated though no
   `PrintJob` model exists. Options: **(a) ★ recommended**: write a real help text in both languages
   (one placeholder name per line, filled from the request parameter of that name, `$name` in the
   template) and drop the `print_job` keys; (b) keep.

**PRN-025 The schema.** Given the six migrations, then `printers` has `id, name, description, ip,
template, qty, translation, created_at, updated_at, temperature, print_template_id, default, port`
(`port` default 9100, `default` default false, indexes on `name`, `description`, `ip`,
`print_template_id`, no foreign key) and `print_templates` has `id, name, description, template,
translation_matrix, created_at, updated_at`; every step is `if_not_exists`, so it runs on a database
that already has the tables. The gem's `db/migrate` is appended to the host's migration paths.

**PRN-026 No ability of its own.** Given any user, then `Abilities::ThecorePrintCommon.new(user)` adds
no rule (0 rules): access to `Printer`, `PrintTemplate` and the endpoint comes from the host's other
abilities and role permissions (PRN-001).

**PRN-027 Nothing at boot, no routes, a seed that prints.** Given the app booted, then the gem draws
no route (no path containing `print` in the Dummy app), its `after_initialize` block does nothing, and
`thecore:db:seed` prints `Loading ThecorePrintCommons seeds` and writes nothing (read only).

**PRN-028 Translations.** Given locale `en`, then `Printer.human_attribute_name(:default)` is
`"Active"` (`"Attiva"` in `it`), models are `Printer`/`Printers`, `Print Template`/`Print Templates`
(`Stampante`/`Stampanti`, `Modello di Stampa`/`Modelli di Stampa`); in `it`,
`admin.help.print_template.translation_matrix` is missing (an empty YAML value).

## Optional integrations

Every guard on a constant outside the gemspec's dependency closure, classified at the ATOM test
standard adoption (#3, 2026-12-10) per thecore ADR 0014, checked again by the full draft of
2026-12-13: the code has no guard left (no `defined?`, `const_defined?`, `constantize`,
`rescue NameError` or `respond_to?`). Not integrations: `NonCrudEndpoints` and `ModelDrivenApi`
(model_driven_api), `ThecoreBackgroundJobs` (thecore_background_jobs), the RailsAdmin DSL
(thecore_ui_rails_admin) and `ApplicationRecord` are all in the gemspec's closure; `Socket` is Ruby's.
The host's `Ability` (into which the empty `Abilities::ThecorePrintCommon` is merged by
thecore_auth_commons) is the usual host contract.

| guard | seam | kind | action |
| --- | --- | --- | --- |
| `Object.const_defined?('RailsAdminToggleable')` | `RailsAdmin::Printer` (`default` field) | D | Deleted in 3.4.0: no release/3 host lockfile resolves `rails_admin_toggleable`; `default` stays the plain boolean field |
