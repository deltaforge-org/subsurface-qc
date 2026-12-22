# How QC works

DeltaForge Subsurface QC checks the files of a delivery as they arrive, against
rules a business writes down. It never changes a file. The answer is a findings
table with one row per rule per file, and a verdict for each file. It can also
say what the files hold ([What the files hold](#what-the-files-hold)).

## A run, step by step

1. **The delivery is listed.** Every file of the paths given, and of the folders
   below them unless `--no-recurse`.
2. **Each file's format is told by its content**, by the signature table
   DeltaForge's DISCOVER reads: a renamed SEG-Y file is checked as SEG-Y, and
   `core.file.extension` reports its name. A file whose content carries no
   signature is taken by its extension, unless that extension is one an ordinary
   format shares (`.xml`, `.json`, `.ndjson`, `.txt`, `.dat`). A file of no
   format QC reads (a script, a picture) is passed over and counted. A `.gz`
   file is told by what it holds.
3. **The rule packs are read and compiled** for each format: the built-in
   library and the packs of `--rules`, chosen by `--packs`, `--group`,
   `--subgroup`, `--test`, `--exclude`, `--status` and `--min-severity`; a
   run that names no group and no subgroup takes the default set, the
   Standard rules and a business's own, and leaves the Extended rules out
   ([Groups and the default set](rule-packs.md#groups-and-the-default-set)).
   Everything wrong with a pack is found here, before any file is opened: an
   unknown kind or argument, a pattern or expression that does not compile, a
   vocabulary, dataset, lookup or parameter nobody declared, a rule id given
   twice.
4. **The master data the rules read is read**, each dataset once
   ([Master data](master-data.md)).
5. **Each file is checked**, several at once (`--jobs`), every rule decided:
   - what the file is as stored: its name, path, size and last byte;
   - what its reader says it is: its version, its parts;
   - its header, through the format's own header view;
   - its lookups' rows of the master data;
   - the columns and the rows of each part a rule reads, every rule on one part
     sharing one pass over it.
6. **The findings are listed**, the worst file first, each file's failures
   first.

A rule reads only what it needs, which is what keeps QC fast: a pack of naming
rules never opens a file, a pack of header rules reads the header views and
nothing else, and every data rule on one part of a file shares one pass. A
large LAS file is read in blocks at once (`--parallelism`).

QC is not a second parser. Every fact a rule reads comes from the format's own
reader: its version, its parts, its header view, its rows, and what it read past
(the reader's notes, which `reader_note` reads).

## Formats

QC reads these formats; a pack's `formats` and a rule's `formats` name them.

| Name | Format | Header view | Header sections |
| --- | --- | --- | --- |
| `las` | LAS 1.2, 2.0, 3.0 | yes | `version`, `well`, `curve`, `parameter` (LAS section kinds), or the `~` line as written (`~WELL INFORMATION`) |
| `segy` | SEG-Y | yes | `binary header`, `textual header` (its card images, by `line`) |
| `dlis` | DLIS, API RP66 V1 and V2 | yes | Set types (`ORIGIN`, `PARAMETER`, `DLIS-CONTEXT`, `FRAME`), with object names (`object`) and attribute labels (`name`) |
| `segd` | SEG-D rev 1 to 3 | yes | `general header`, `channel set` |
| `zmap` | ZMAP+ grid | yes | `grid` |
| `irap` | Irap binary and ASCII | yes | `grid` |
| `rmswell` | RMS well | yes | `well`, `log` |
| `ukooa` | UKOOA P1/90, SEG-P1, IOGP P1/11 | yes, its records | Each header record as its records view names it (`H0100` of a P1/90 file, `OGP` or `HC,1,0,0` of a P1/11 file), with its description as `name` |
| `bingrid` | IOGP P6/11 | yes, its records | Each record that is not a position (`HC,1,0,0`), with its description as `name` |
| `p2nav` | IOGP P2/11 | no | |
| `lis` | LIS-79 | yes, its records | Each record that is not a frame, by its record name, its values by `name` |
| `witsml` | WITSML 1.3.1.1 to 2.1 | no: a document's objects are parts ([WITSML objects](#witsml-objects)) | |
| `resqml` | RESQML 2.0.1, 2.2 | no | |
| `zgy` | ZGY | no | |
| `sgz` | SGZ | no | |
| `vds` | VDS | no | |
| `ags4` | AGS4 | no | |
| `grdecl` | ECLIPSE GRDECL | no | |
| `roff` | ROFF binary and ASCII | no | |
| `eclipse` | ECLIPSE binary output | no | |
| `eclipsedeck` | ECLIPSE input deck | no | |
| `shapefile` | ESRI Shapefile | yes | `main file header` (the `.shp`'s first 100 bytes: `shape_type`, `xmin` to `mmax`), `projection` (the `.prj`: `wkt` as written, and `kind`, `name`, `authority`, `code` of its root), `code page` (the `.cpg`) |
| `geotiff` | GeoTIFF and BigTIFF | no | |

`ssqc formats` lists the formats and the extensions that name them.

### Headers

A header field has a section, a name, and where the format has them an object
and a line; a value as text or as a number; and the unit it declares. A rule
names a field by what it has ([fields](check-kinds.md#header-fields-field-fields-left-right-null_field-step_field)),
and an expression reads its value as `$header.<section>.<name>` and its unit as
`$unit.<section>.<name>`. Values are read as written: a LAS `NULL` such as
`-999.25` is a value in the header, which `null_field` or `nullif` makes no
value. A rule on the header of a format with no header view is
`not_applicable`.

### Parts

A file is rarely one table. A LAS 3.0 file carries a log, core and tops; a DLIS
file several frames; an AGS4 file a table per group; a GeoTIFF its tags. Each
format lists its parts, and a data rule reads the part its format reads by
default, or the one its `part` names
([part](check-kinds.md#the-part-part)). A rule on a part the file does not hold
is `not_applicable`, and `part_present` asks whether it is there.

Columns are read as the file names them; a rule's column names are matched
ignoring case, or once both are reduced to letters, digits and `_`. On the rows
a rule reads, a declared null (a LAS `NULL`, a DLIS absent value) is no value.

### WITSML objects

A WITSML document's objects are its parts, read as the document streams by and
never held whole, a row at a time. In 1.3.1 and 1.4.1 the objects are the
elements of a root named for several of them (`wells` holds `well`,
`trajectorys` holds `trajectory`); in 2.0 and 2.1 the root is the object.

| Part | `part` | One row per |
| --- | --- | --- |
| The first kind of object the document holds | none: the part read by default | object |
| Each kind of object | `{ object: well }`, `{ object: trajectory }`, `{ object: log }` | object |
| Each kind of record an object repeats | `{ object: well/wellDatum }`, `{ object: trajectory/trajectoryStation }`, `{ object: mudLog/geologyInterval }`, `{ object: log/logCurveInfo }` | record |
| The measurements of its logs | `{ log_data: 'true' }`, with `long_form: 'true'` for a row per value | index step, or value |

- **A record** is an element inside an object that carries a `uid` or a
  `uuid`, as a trajectory station or a well datum does, or one the document
  writes more than once in one place, as the parameters of a 1.3.1 log. Its
  `object` is its path from its object as the document names it, its case
  aside: `trajectory/trajectoryStation` also reads the
  `Trajectory/TrajectoryStation` of a 2.1 document. A part the document does
  not hold is `not_applicable`, and its contents view lists the parts it does.
- **Columns** are named from the row element down, in lower case with `_`
  between words: `statusWell` is `status_well`, `commonData/itemState` is
  `common_data_item_state`. An attribute is `attr_` and its name: the row's own
  `uid` is `attr_uid`, the `uom` of `waterDepth` is `water_depth_attr_uom`. A
  rule may write a name either way (`statusWell` or `status_well`).
- **A measure**, an element with a `uom`, is a number when every value of it in
  the document is one. Its `uom` is a column of its own on every row,
  `<name>_attr_uom`, as every attribute is; and when every row gives the same,
  it is also the measure's unit, which `unitOf` and `column_unit_is` read. When
  rows give different units the measure has none, and `<name>_attr_uom` holds
  each row's.
- **A record's row has what its object said before it**, and what any record
  it is inside said, under their names: a station's `trajectory_attr_uid` and
  `trajectory_name_well`, a datum's `well_name` and `well_status_well`. What an
  object says after its records (a trajectory's `commonData` after its
  stations) is not on them. The rows of a record part are the records of
  every object of the document in turn, so `previous()` on the first station
  of a second trajectory reads the last station of the first; a rule keeps to
  one object by comparing `trajectory_attr_uid` with
  `previous(trajectory_attr_uid)` (`trajectory_name`, for trajectories
  written without a uid).
- **The columns of a 1.4.1 trajectory station**, for example, are `md`,
  `tvd`, `incl`, `azi`, `dls`, `disp_ns`, `disp_ew`, `vert_sect`,
  `type_traj_station` and `type_survey_tool`, each measure with its `uom` as
  `md_attr_uom`, and the trajectory's own fields as `trajectory_...`.
  `ssqc metadata <file> --parts` lists every column of every part of a
  document.
- Everything else is text, as the document writes it. The measurements of a
  log are no column of an object; `log_data` reads them.
- **WITSML has no header view**: what a document says of its wells is in the
  columns of these parts. A rule on one well's status reads `{ object: well }`;
  a fact of a file for a dataset made of the delivery reads `$stat` or
  `unitOf` of such a part.
- **A document cut short or damaged** fails `readable`, and every rule that
  reads its parts cannot be decided; a run's `on_damage = 'stop'` reads the
  rows that ended before the damage.

A pack of such rules is in [Rule packs](rule-packs.md#rules-on-a-part-of-a-file).

## What a rule comes to

| Outcome | Means |
| --- | --- |
| `pass` | The file meets the rule |
| `fail` | It does not |
| `not_applicable` | The rule does not apply to the file: another version or format, a `when` not met, a field, column or part the file does not have, a lookup that found no row to compare |
| `not_evaluated` | The rule could not be decided, because what it reads could not be read: a file that does not read as its format, a header that cannot be read, a value an expression cannot work with, a limit such as `max_keys` passed |

Only `fail` counts against a file. A rule that does not apply or could not be
run says nothing against it, and its finding says why.

## The verdict of a file

A file is as good as its worst failure:

| Verdict | When |
| --- | --- |
| `invalid` | A `critical` rule failed: the file is empty, does not read as its format, or its data does not read to its end (the built-in critical rules), or a business's own critical rule failed |
| `errors` | An `error` rule failed |
| `warnings` | A `warning` rule failed |
| `valid` | No rule failed, or only `info` rules |

The verdict is of every rule that ran, before `--outcomes` chooses the rows
kept, so a file is invalid whether or not its failures are listed.

## Findings

One row per rule per file, in the order a person reads a finding. Read findings
by column name: a position is not a contract.

| Column | What it holds |
| --- | --- |
| `file_path` | The file judged |
| `verdict` | The file's verdict, on each of its rows |
| `outcome` | `pass`, `fail`, `not_applicable` or `not_evaluated` |
| `severity` | `info`, `warning`, `error` or `critical`, after any override |
| `rule_id`, `title` | The rule |
| `message` | Why the rule came to its outcome |
| `observed`, `expected` | What was found and what the rule expected, in a few words, on every rule that passed or failed, so a result can be checked by hand. A rule on one thing names its value (a header field's, a file's version, its row count); a rule on several names them or says how they came out (the values of a range from least to greatest, each header field and its value, the columns and their units, `3 of 52 checked fail`), with the places it failed in `examples`. An `assert` lists every value it read in `observed`. Where a rule gives no words of its own, `expected` is what the rule checks |
| `failures`, `checked` | How many things failed the rule, of how many it looked at, where it counts them |
| `examples` | The first places it failed: a row, a line, a column, a field; for a lookup, the nearest values of the key (`--examples`, 5 by default) |
| `remediation` | From the rule |
| `version` | The format version the file declares |
| `pack`, `group`, `subgroup` | Where the rule sits in a library |
| `category`, `dimension`, `status` | What the rule looks at, what it measures, and its status |
| `reference` | The standard or document the rule comes from |
| `run_id` | The run, the same on every finding of it, so findings kept in a database or a lake are told apart by run |
| `checked_at` | When the run began, in UTC |
| `tool` | What ran it: `ssqc 1.8.10`, `DeltaForge 1.8.0 SSQC`, `DeltaForge <version> FLOW` (a qc flow) |
| `rule_library` | The commit of the built-in rule library the run took; empty when it left the library out |
| `rules_sha256` | The SHA-256 of your own rule files as the run read them, so a result can be traced to the version of your rules it was judged by; empty when the run took none |
| `file_sha256` | The SHA-256 of the file's bytes, so a result can be traced to the exact file that was checked. Empty with `--no-hash` (`HASH = false` in SQL), or when the file could not be read to its end |

The order is the engine's, so the report on a terminal, the JSON and CSV output
and DeltaForge's `SSQC` statement show the same thing:

- **Files**: the worst verdict first, in path order among equals.
- **Rows of a file**: failures, the most severe first; then `not_evaluated`, the
  most severe first; then `not_applicable`; then `pass`. The rows of one
  standing are listed by what the rule checks (its title), A to Z, then by its
  id, so every run lists the same tests in the same order.

A run also says which master data it read: each dataset's name, rows, columns,
file and SHA-256, and the day its data is from.

## What the files hold

To check an import, use [the metadata file](qc-file.md#the-metadata-file): one page
of key numbers for each file, in its format's own terms. A log gives its curves,
rows and depths, a seismic file its traces, a model its cells and porosity, each
with values at known places to look up where the file went.

A check says whether a file is right. `ssqc metadata` says what it holds, so you
can confirm that a file was parsed correctly, and that a copy of it, such as a
table in a lake, is complete. No rule runs, and each part is read once to its
end as a table over the file reads it: with the reader options given and nothing
of QC's own (a LAS file's declared null is a value unless `blank_undefined` says
otherwise, as in such a table).

The metadata of a file is one dataset:

- **The file**: its format, the version it declares, its size, and
  optionally its SHA-256.
- **Its header's values**: each with its section, its line, its name and its
  unit, as the file writes it.
- **Its columns**: for each part, its rows; for each column, its type and unit,
  how many rows hold a value, how many hold none, and the least and the greatest
  value (none for a list or a structure).
- **The proof row**: the values of one row of each part, the first of the rows
  with the most values, the same row every time the file is read.

In DeltaForge the same run is `SSQC ... WITH (RESULT = 'metadata')`, and
`RECONCILE = '<zone>.<schema>.<table>'` holds each file to the Delta table it was
converted into: the same rows, every column's values, least and greatest alike,
and the proof row there, value for value. See
[The metadata of a file](command-line.md#the-metadata-of-a-file).
