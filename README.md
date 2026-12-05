# DeltaForge Subsurface QC

Quality control for incoming subsurface files, against rules you write down.

DeltaForge Subsurface QC reads each file of a delivery with the reader for its
format and holds it to rule packs. It looks at the file's name and the folder
it was put in, its size, whether it reads as its format at all, what its
header declares, and what its columns and values hold. It reports what it
finds and never changes a file. The result is a findings table with one row
per rule per file.

This repository holds the documentation, the rule library DeltaForge
Subsurface QC ships with, an example pack, and under Releases the
`subsurface-qc` command line for Linux and Windows. The source code is not
public.

## What is here

| Path | What it is |
| --- | --- |
| `rules/<pack>/` | The rule library DeltaForge Subsurface QC ships with: a folder for each pack (`core` for every file, and one for each format), and in it a file for each subgroup |
| `examples/rules/example.yaml` | An example of a business's own pack; every name and value in it is made up |
| Releases | `subsurface-qc-<version>-linux-x64.tar.gz` and `subsurface-qc-<version>-windows-x64.zip`, each with a GPG signature, and `SHA256SUMS-subsurface-qc` |

## Download and run

Download the archive for your system from Releases and unpack it. The Windows
program is signed with Authenticode. To check a download against the
published checksums:

```sh
sha256sum --check --ignore-missing SHA256SUMS-subsurface-qc
```

Then check a delivery against the built-in packs and your own:

```sh
subsurface-qc check ./delivery --rules ./my-rules
subsurface-qc check ./delivery --rules ./my-rules --format json --output findings.json
```

Each file is checked as the format its content is, by the same signature
table DISCOVER reads, so a renamed file is checked as what it is and
`core.file.extension` reports its name. A file whose content carries no
signature is taken by its extension, unless that extension is one an ordinary
format shares (`.xml`, `.json`, `.ndjson`, `.txt`, `.dat`).

On a terminal the report lists the files worst first, each with its verdict
(`invalid`, `errors`, `warnings` or `valid`) and the rules that failed under
it, and closes with a summary. A line on standard error shows how far the run
is while it checks. Colour follows the terminal, `NO_COLOR` and `--color`; a
file written with `--output` never has colour.

A run can be the whole library, one group of it, one subgroup, or one test:

```sh
subsurface-qc check ./delivery --group LAS
subsurface-qc check ./delivery --group LAS --subgroup "~Version section"
subsurface-qc check ./delivery --test las.structure.version
```

| Command | What it does |
| --- | --- |
| `subsurface-qc check <paths>` | Checks files, and the files of folders (the folders below them too, unless `--no-recurse`) |
| `subsurface-qc rules check <paths>` | Checks rule packs without any data: every pack parses and compiles for every format it is for |
| `subsurface-qc rules list --as <format>` | Lists the rules a check of one format runs |
| `subsurface-qc formats` | Lists the formats QC reads and the extensions that name them |

`check` takes these options:

| Option | What it does |
| --- | --- |
| `--rules <path>` | A rule file, or a folder read for every `.yaml`, `.yml` and `.json` file below it (its hidden folders, such as `.git` and `.github`, left out); give it more than once for more |
| `--packs <names>` | The packs to run: `all` (the default), or pack names with commas between them |
| `--as <format>` | Take only the files of this format. Without it, each file is of the format its content is (the signature table DISCOVER reads), or of the one its extension claims when the content carries no signature |
| `--group <names>` | Only the rules of these groups, with commas between them |
| `--subgroup <names>` | Only the rules of these subgroups (with `--group` too, a rule has to be in both) |
| `--test <ids>` | Only these tests: rule ids, or the beginning of ids followed by `*`; a test named exactly runs whatever its status (`--include` is the same option) |
| `--exclude <ids>` | Not these rules |
| `--status <statuses>` | The rule statuses to run: `active` (the default), `inactive`, `development`, or `all` |
| `--no-built-in` | Leave the built-in library out, so the run is only the packs of `--rules` (`rules check` and `rules list` take it too) |
| `--min-severity` | Only the rules of this severity or above: `info`, `warning`, `error` or `critical` |
| `--set <name=value>` | Set a rule parameter for this run, by its full name, as `--set las.depth_tolerance=0.01`; give it more than once for more |
| `--outcomes` | Only the findings of these outcomes |
| `--examples <n>` | How many places a failing rule lists, from 0 to 1000 (5 by default) |
| `--fail-on <severity>` | Exit with status 1 when a rule of this severity or above fails: `info`, `warning`, `error` (the default), `critical` or `never` |
| `--format <table, json or csv>` | A report to read (the default), or every finding as JSON or CSV |
| `--output <file>` | Write to a file instead of standard output |
| `--color <auto, always or never>` | Colour in the report: on a terminal (the default, unless `NO_COLOR` is set), always, or never |

The exit status is 0 when no rule failed at or above `--fail-on`, 1 when one
did, and 2 when the run could not be made (a path, an option or a rule pack
that is wrong). In a rules repository's CI, `subsurface-qc rules check .`
refuses a pack that is wrong before it reaches a delivery.

## The rule library

The rules under `rules/` are the ones every `subsurface-qc` release runs when
no pack is named: each release embeds the library as it stood when the release
was built, and `subsurface-qc --version` names the commit it was taken from.
A pack is a folder, and each file in it holds the rules of one subgroup, so
`rules/las/4-data.yaml` is the `~A section` subgroup of the `LAS` group. The
number in front of a file's name only keeps the files in the order a run
reports them.

Every format QC reads has a pack. The `core`, `las`, `segy` and `dlis` packs
are active. The packs of the other formats are in development: a run leaves
them out unless it asks for `--status development` (or `all`), until they
have been run against real deliveries.

| Pack | For | Group, and its subgroups | What it holds |
| --- | --- | --- | --- |
| `core` | every format | Every file: File, Naming, Structure, Data | The file is not empty (critical), has the extension of the format its content is, has a portable name, has no namesake in the delivery, reads as its format (critical) and holds data |
| `las` | LAS 1.2, 2.0 and 3.0 | LAS: ~Version section, ~Well section, ~Curve section, ~A section, File | The version and well sections the Log ASCII Standard requires, a unique well identifier, unique curve names, an index curve with its unit, index values that are complete, in order and at the declared step, start and stop values that match the data, a reading for every curve on every line, readings apart from each other, missing readings written as the declared NULL, a region (2.0) and a valid delimiter (3.0), the departures from the standard the reader read past, no duplicate files, and a last line that ends |
| `segy` | SEG-Y | SEG-Y: Binary header, Textual header | The declared revision, sample interval, samples per trace and measurement system, and a textual header written as card images |
| `dlis` | DLIS (API RP66 V1 and V2) | DLIS: Storage unit label, ORIGIN set, Frames, File | The declared version, an ORIGIN set, the well, field and company named (in the ORIGIN in V1, in the DLIS-CONTEXT object in V2), frames that read to their end, and no duplicate files |
| `segd` | SEG-D rev 1 to 3 | SEG-D: General header, Channel sets, Traces | A published revision, the date and time of the first scan, the general header blocks revision 3 requires, at least one scan type, a defined base scan interval, demultiplexed format codes in rev 3, numbered channel sets with their sampling interval, traces that read and are told apart |
| `ukooa` | UKOOA P1/90, SEG-P1, IOGP P1/11 | P1 navigation: Positions | A line name and point number on every position, latitudes and longitudes within range, a day of the year and a valid time of day |
| `bingrid` | IOGP P6/11 | P6/11 bin grid: Format, Positions | The declared format version, bin grid and map coordinates on every position, a header that says which is which, defined perimeter segment methods, and no position given twice |
| `p2nav` | IOGP P2/11 | P2/11 positioning: Format | The declared format version, and records that read to their end |
| `lis` | LIS-79 | LIS: Frames | Frames that read to their end, a depth that runs one way, and curves that declare their units |
| `witsml` | WITSML 1.3.1.1, 1.4.1.1, 2.0 and 2.1 | WITSML: Logs | A published version, log data that reads, and curve mnemonics without the characters WITSML forbids |
| `resqml` | RESQML 2.0.1 and 2.2 | RESQML: Objects | A published version, canonical and unique uuids, and a citation title, originator and creation time on every object |
| `zmap` | ZMAP+ | ZMAP+: Header, Nodes | More than one row and column, a valid field width, nodes starting in column 1, an X and a Y extent the right way round, and a node block that reads |
| `irap` | Irap binary and ASCII | Irap surface: Surface | A Y increment that is not negative, and nodes that read |
| `rmswell` | RMS well | RMS well: Well | Format version 1.0, a well head that names and places the well, and samples that read |
| `zgy` | ZGY | ZGY: Traces | Bricks that decode, and one trace for each inline and crossline |
| `sgz` | SGZ | SGZ: Traces | Compressed blocks that decode |
| `vds` | VDS | VDS: Traces | Chunks that decode, every trace read to its end |
| `ags4` | AGS4 | AGS4: File, Groups, Names and types, References | A published edition, ASCII text, the PROJ, TRAN, UNIT and TYPE groups (one PROJ and one TRAN row) in an AGS4 edition, group and heading names of the AGS4 form, AGS4 data types, every unit, data type and pick-list value listed in its group, and the record link delimiter and concatenator |
| `grdecl` | ECLIPSE GRDECL | GRDECL: Cells | Cells that read, no keyword that changes arrays after the file writes them, porosity, net-to-gross, permeability and active cell values within range, and (inactive, for a delivery that requires it) the corner-point geometry in every file |
| `roff` | ROFF binary and ASCII | ROFF: Cells, Tags | The version tag, cells that read, porosity, net-to-gross and permeability within range, a file type RMS writes, and corner splits of 1, 2, 4 or 8 |
| `eclipse` | ECLIPSE binary output | ECLIPSE output: Grid, Summary specification, Initial properties | Arrays that read, the keywords an EGRID and an SMSPEC are built from, MAPUNITS and GRIDUNIT of METRES, FEET or CM, and INIT porosity, net-to-gross and permeability within range |
| `eclipsedeck` | ECLIPSE input deck | ECLIPSE deck: Sections | Records that read, the RUNSPEC, GRID, PROPS, SOLUTION and SCHEDULE sections of a .DATA deck, keywords of up to eight characters, and the unit system given in RUNSPEC |
| `shapefile` | ESRI Shapefile | Shapefile: Features | Shapes and attribute records that read, and no record left marked deleted |
| `geotiff` | GeoTIFF and BigTIFF | GeoTIFF: Images, Cloud optimised, Georeferencing | Strips or tiles all present, a positive pixel scale, EPSG codes in range, a GeoKeyDirectory and a tie to model space, and (inactive, for a delivery that requires cloud optimised files) tiled images with square tiles |

The library holds only what follows from a published standard or from the
file's own declarations. Naming conventions, curve lists and plausible ranges
belong to a business, in a pack of its own. That pack can also change the
severity of a built-in rule, or turn it off, with `overrides`.

The library grows through pull requests to this repository. A new rule comes
in with `status: development`, so a run leaves it out unless it asks for
`--status development` or names the rule with `--test`; it becomes `active`
once it has been run against real deliveries and reports what it should.

A copy of the library has the built-in packs' names, so it is checked and run
in place of the built-in library, not beside it. Before opening a pull
request, check the changed library, then run it over a delivery:

```bash
subsurface-qc rules check rules --no-built-in
subsurface-qc check ./delivery --rules rules --no-built-in --status all
```

The first reads every pack the way a release will and refuses one that is
wrong; the second shows what the changed rules find.

## Rule packs

A rule pack is a YAML file; JSON is read the same way. Keep your packs in a git
repository of your own, so every change to a rule is reviewed, kept in its
history and can be rolled back.

```yaml
pack: example
version: '1'
title: Example company delivery rules
formats: [las]
rules:
  - id: example.curves.gamma_ray
    title: The log carries a gamma ray curve
    severity: error
    category: business
    dimension: completeness
    check: { kind: column_present, columns: [GR] }
overrides:
  - rule: core.file.name_characters
    severity: error
  - parameter: las.depth_tolerance
    value: 0.01
```

A pack has a `pack` name, and every rule id in it begins with that name and a
dot. It may also have a `version`, a `title`, a `description`, the `formats`
it is for (every format when there are none), `vocabularies` (named lists of
values a check can refer to), `parameters`, its `rules` and its `overrides`. An
override names a `rule` of any pack and gives it a new `severity`, or
`enabled: false`; or it names a `parameter` of any pack and gives it a `value`.

A parameter is a value a pack's rules read by name, so a business sets its
tolerances without copying the rules that use them. A pack declares it with
a default:

```yaml
parameters:
  depth_tolerance:
    default: 0.001
    description: How far the first and last index values may be from STRT and STOP
```

and a check reads it as a whole value, `'${depth_tolerance}'` in its own pack
or `'${las.depth_tolerance}'` in another. A run's value (`--set`, or SSQC's
`PARAMETERS`) wins over an override, which wins over the default. A name no
pack declares is an error wherever it is written, so a misspelt setting never
silently does nothing.

A pack can be spread over several files, each with the same `pack` name, so a
library keeps `rules/las/1-version.yaml` and `rules/las/4-data.yaml` as one
pack `las`. A file may set `group`, `subgroup` and `status` once for all of its
rules; a rule that sets its own keeps its own. The files of one pack may
repeat its title, version and formats but not contradict them, and a rule id
given twice is an error.

A rule has these fields:

| Field | What it holds |
| --- | --- |
| `id` | Unique, beginning with the pack's name and a dot |
| `title` | What the rule asks, as a statement |
| `group` | Optional: the group of the library it belongs to, which a run can be limited to |
| `subgroup` | Optional: the subgroup within its group |
| `status` | `active` (the default: it runs), `inactive` (kept, not run, its id never reused) or `development` (runs only when a run asks for it) |
| `severity` | `info`, `warning`, `error` or `critical`: a critical rule that fails makes the file invalid |
| `category` | `file`, `naming`, `structure`, `header`, `data` or `business` |
| `dimension` | `completeness`, `validity`, `consistency`, `conformity`, `uniqueness`, `accuracy` or `integrity` |
| `description` | Optional: what the rule is about |
| `reference` | Optional: the standard or convention it comes from, carried into each finding |
| `remediation` | Optional: what to do when it fails, carried into each finding |
| `formats`, `versions` | Optional: the formats and format versions the rule is for |
| `when` | Optional: a condition on a header field, on a named part of the file name, or on whether the file holds a part (`when: { part: GRIDHEAD }`, with `negate: true` for a file that does not) |
| `check` | The check: a `kind` and its arguments |

YAML is read strictly. `true` and `false` are the only booleans, so a country
code such as `NO` stays text. A number written with a leading zero, such as
`007`, stays text. A key given twice is an error, and so is a field a rule
does not have.

## Check kinds

| Group | Kinds |
| --- | --- |
| File and name | `file_name_matches`, `file_name_forbids`, `path_matches`, `file_size`, `extension_in`, `unique_in_folder`, `ends_with_line_end` |
| Structure | `readable`, `version_declared`, `version_in`, `part_present` |
| Header | `header_field_present`, `header_field_absent`, `header_field_matches`, `header_field_range`, `header_field_in`, `header_field_date`, `header_field_matches_file_name`, `header_names_unique`, `header_fields_compare` |
| Columns | `column_present`, `column_absent`, `columns_allowed`, `column_unit_declared`, `column_unit_is` |
| Values | `data_readable`, `reader_note`, `row_count`, `null_fraction`, `value_range`, `value_in`, `value_not_in`, `value_matches`, `value_date`, `monotonic`, `regular_step`, `end_matches_header`, `column_matches_header`, `flat_run`, `spike`, `unique`, `text_holds_numbers`, `columns_compare`, `reference_resolves` |

A check on columns names them, or selects them with `$first`, `$numeric`,
`$numeric_except_first`, `$text`, `$all` or `$quantity:<name>`.

A check that looks at rows one by one takes `where`: the rule is held only to
the rows where every condition holds. A condition names a column and gives
one of `in`, `not_in` or `pattern`, ignoring case unless it says
`case_insensitive: false`. It is how a rule is about one tag, keyword or
heading of a part that lists them all, one a row. This one says a GeoTIFF
holds its GeoKeyDirectory tag (34735):

```yaml
check:
  kind: row_count
  min: 1
  part: { tags: 'true' }
  where: { column: tag, in: [34735] }
```

A row with no value in the column is not `in` a list and matches no pattern.
`row_count` with `where` counts the rows chosen, so `min: 1` says a row of
that kind is there. Rules look at columns of single values; a column that
holds a list on each row is not looked into.

`columns_compare` holds two columns of each row to one another (`left`,
`compare`, `right`, and a `tolerance`), and `header_fields_compare` does the
same for two header fields. `compare` is `equal`, `not_equal`, `less`,
`less_or_equal`, `greater` or `greater_or_equal`.

`reference_resolves` looks every value of its columns up in a column of a
part of the same file, the `target`, which may have its own `where`. A file
that does not hold the target part lists nothing, so every value fails:

```yaml
check:
  kind: reference_resolves
  columns: [unit]
  target: { part: { group: UNIT }, column: UNIT_UNIT }
```

## Findings

| Column | What it holds |
| --- | --- |
| `file_path` | The file judged |
| `version` | The format version the file declares |
| `verdict` | The file's verdict, on each of its rows: `invalid` when a critical rule failed, then `errors`, `warnings` or `valid` |
| `rule_id`, `pack`, `group`, `subgroup`, `title` | The rule, and where it sits in the library |
| `category`, `dimension` | What the rule looks at, and what it measures |
| `severity` | How much a failure matters, after any override |
| `status` | The rule's status |
| `outcome` | `pass`, `fail`, `not_applicable` or `not_evaluated` |
| `failures`, `checked` | How many things failed the rule, of how many it looked at, where it counts them |
| `observed`, `expected` | What was found and what the rule expected, in a few words |
| `message` | Why the rule came to its outcome |
| `examples` | The first places it failed: a row, a line, a column or a field |
| `reference`, `remediation` | From the rule |

Not every rule is equal. A file is as good as its worst failure: `invalid`
when a critical rule failed (the file is empty, not readable as its format,
or its data does not read to its end), `errors` when an error rule did, then
`warnings`, or `valid`. A rule that does not apply or could not be run says
nothing against a file.

`not_applicable` means the rule does not apply to the file: another version,
another kind of file, or a field or column the file does not have.
`not_evaluated` means the rule could not be run, because what it reads could
not be read.
