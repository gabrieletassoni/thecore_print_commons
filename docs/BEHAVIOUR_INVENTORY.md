# Behaviour inventory: thecore_print_commons

- **ATOM**: thecore_print_commons, release line 3 (3.4.0)
- **Last full audit**: none
- **Seams**: `Endpoints::Printer#print_single_barcode` (not drafted) · `PrintJob#perform` (not drafted) · `Printer` (validations, `#is_online`; not drafted) · `RailsAdmin::Printer`, `RailsAdmin::PrintTemplate` (not drafted)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `PRN-`, to
confirm with the first draft). Inventory, tests and code change in the same commit.

## Optional integrations

Every guard on a constant outside the gemspec's dependency closure, classified at the ATOM test
standard adoption (#3, 2026-12-10) per thecore ADR 0014.

| guard | seam | kind | action |
| --- | --- | --- | --- |
| `Object.const_defined?('RailsAdminToggleable')` | `RailsAdmin::Printer` (`default` field) | D | Deleted: no release/3 host lockfile resolves `rails_admin_toggleable`; `default` stays the plain boolean field |
