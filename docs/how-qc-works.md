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
   `--subgroup`, `--test`, `--exclude`, `--status` and `--min-severity`.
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
| `ukooa` | UKOOA P1/90, SEG-P1, IOGP P1/11 | no | |
| `bingrid` | IOGP P6/11 | no | |
| `p2nav` | IOGP P2/11 | no | |
| `lis` | LIS-79 | no | |
| `witsml` | WITSML 1.3.1.1 to 2.1 | no | |
| `resqml` | RESQML 2.0.1, 2.2 | no | |
| `zgy` | ZGY | no | |
| `sgz` | SGZ | no | |
| `vds` | VDS | no | |
| `ags4` | AGS4 | no | |
| `grdecl` | ECLIPSE GRDECL | no | |
| `roff` | ROFF binary and ASCII | no | |
| `eclipse` | ECLIPSE binary output | no | |
| `eclipsedeck` | ECLIPSE input deck | no | |
| `shapefile` | ESRI Shapefile | no | |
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
| `observed`, `expected` | What was found and what the rule expected, in a few words. An `assert` lists every value it read in `observed` |
| `failures`, `checked` | How many things failed the rule, of how many it looked at, where it counts them |
| `examples` | The first places it failed: a row, a line, a column, a field; for a lookup, the nearest values of the key (`--examples`, 5 by default) |
| `remediation` | From the rule |
| `version` | The format version the file declares |
| `pack`, `group`, `subgroup` | Where the rule sits in a library |
| `category`, `dimension`, `status` | What the rule looks at, what it measures, and its status |
| `reference` | The standard or document the rule comes from |

The order is the engine's, so the report on a terminal, the JSON and CSV output
and DeltaForge's `SSQC` statement show the same thing:

- **Files**: the worst verdict first, in path order among equals.
- **Rows of a file**: failures, the most severe first; then `not_evaluated`, the
  most severe first; then `not_applicable`; then `pass`, in the order the rules
  ran.

A run also says which master data it read: each dataset's name, rows, columns,
file and SHA-256.

## What the files hold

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
