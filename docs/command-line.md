# The command line

`ssqc` checks local files and folders, and runs as an HTTP service
that checks deliveries in Azure storage ([The service](service.md)). It needs
nothing else installed. Install it from a package manager, or download it from
the releases of this repository:

| Where | Command |
| --- | --- |
| Python | `pip install deltaforge-subsurface-qc` (also [a Python API](python.md)) |
| Windows | `winget install DeltaForge.SubsurfaceQC`, `choco install deltaforge-subsurface-qc`, or `scoop install deltaforge-subsurface-qc` from the bucket `https://github.com/deltaforge-org/scoop-bucket` |
| Linux and macOS | `brew install deltaforge-org/tap/deltaforge-subsurface-qc` |

```sh
ssqc check ./delivery
ssqc check ./delivery --rules ./my-rules
ssqc check ./delivery --rules ./my-rules --format json --output findings.json
ssqc rules check ./my-rules
ssqc rules list --as las --rules ./my-rules
ssqc formats
ssqc metadata ./delivery --format csv --output metadata.csv
ssqc serve --config service.yaml
ssqc --version
```

## Commands

| Command | What it does |
| --- | --- |
| `check <paths>` | Checks files, and the files of folders (the folders below them too, unless `--no-recurse`), against the built-in rule library and the packs of `--rules` |
| `rules check <paths>` | Checks rule files without any delivery: every file parses and holds well formed packs, and the packs compile beside the built-in library for every format they are for, the datasets their rules use read. `--no-built-in` checks a changed copy of the library itself |
| `rules list` | Lists the rules a check of one format would run (`--as`, `las` by default), in the order it runs them, with the same rule options as `check`. It reads no master data and runs no fetch program |
| `formats` | Lists the formats QC reads and the extensions a folder is listed for |
| `metadata <paths>` | Writes what each file holds, to confirm that it was parsed and copied correctly: its format and header values, each column's counts, least and greatest, and the values of one row. No rule runs. See [The metadata of a file](#the-metadata-of-a-file) |
| `serve --config <file>` | Runs the QC service of a configuration until it is stopped; `--listen <address>` in place of the configuration's. See [The service](service.md) |
| `--version` | The program's version and the commit of the rule library it embeds |

## Options of `check`

| Option | What it does |
| --- | --- |
| `--rules <path>`, `-r` | A rule file, or a folder read for every `.yaml`, `.yml` and `.json` file below it (its hidden folders, such as `.git` and `.github`, left out); give it more than once for more. A `.json` dataset a pack declares is read as data, not as a rule file |
| `--packs <names>` | The packs to run: `all` (the default), or pack names with commas between them |
| `--as <format>` | Take only the files of this format. A file named on its own whose content carries no signature is read as it |
| `--group <names>` | The groups to run, with commas between them: `Standard`, `Extended`, or a group of your own packs. Naming no group and no subgroup runs the default set, every rule not written `enabled: false` (all but the Extended rules) ([Groups and the default set](rule-packs.md#groups-and-the-default-set)) |
| `--subgroup <names>` | The subgroups to run, beside the groups: a rule runs when its group or its subgroup is named. `--group Standard --subgroup 'Well depths'` is the standard rules and that subgroup of Extended |
| `--test <ids>`, `--include` | Only these rules: ids, or the beginning of ids followed by `*`, which run whether or not they are in the default set. A rule named exactly runs whatever its status |
| `--exclude <ids>` | Not these rules |
| `--status <statuses>` | The rule statuses to run: `active` (the default), `inactive`, `development`, with commas between them, or `all` |
| `--min-severity <severity>` | Only the rules of this severity or above: `info`, `warning`, `error` or `critical` |
| `--no-built-in` | Leave the built-in library out: the run is only the packs of `--rules` |
| `--set <name=value>` | Set a rule parameter for this run by its full name, as `--set las.depth_tolerance=0.01`; give it more than once for more |
| `--outcomes <outcomes>` | Only the findings of these outcomes: `pass`, `fail`, `not_applicable`, `not_evaluated`, with commas between them, or `all` (the default). With `fail` the report lists only the rules that failed |
| `--examples <n>` | How many places a failing rule lists, from 0 to 1000 (5 by default) |
| `--no-recurse` | List only the files directly in a folder |
| `--fail-on <severity>` | Exit with status 1 when a rule of this severity or above fails: `info`, `warning`, `error` (the default), `critical` or `never` |
| `--jobs <n>` | How many files are checked at once (as many as there are processors by default) |
| `--parallelism <n>` | How many blocks of one large file are read at once: a number, or `auto` (the default) for as many as there are processors; 1 reads each file as one stream. What a file is found to be is the same whatever this is |
| `--no-fetch` | Do not run the fetch program a dataset declares: read its file as it is ([Master data](master-data.md#keeping-master-data-current)). `rules check` takes it too |

Options every command takes:

| Option | What it does |
| --- | --- |
| `--format <table, json or csv>` | A report to read (the default), or every finding as a JSON array of objects or as CSV with a header row |
| `--output <file>`, `-o` | Write to a file instead of standard output |
| `--color <auto, always or never>` | Colour in the report: on a terminal unless `NO_COLOR` is set (the default), always, or never. A file written with `--output` never has colour |

## The metadata of a file

`metadata` answers a different question from `check`: not whether a file is right,
but what it holds, so you can confirm that the file was parsed correctly and
that a copy of it, such as a table in a lake, is complete. No rule runs. The
result is one dataset for each file: its format, version and size, the values of
its header, what each column of its data holds, and the values of one row.

```sh
ssqc metadata ./delivery
ssqc metadata ./delivery --parts --hash --format csv --output metadata.csv
ssqc metadata ./delivery --option blank_undefined=true --format json
```

Every row carries the file's `file_path`, `format`, `format_version` (the
version of its standard the file declares), `file_bytes` and `file_sha256` (with
`--hash`). `source` says what the rest of the row is:

| `source` | One row for | Columns |
| --- | --- | --- |
| `header` | Each value of the file's header | `section`, `object` (for a header of objects, as in DLIS), `position` (the line it is on, for a header of lines), `name`, `unit`, `value` |
| `data` | Each column of each part | `part`, `part_options`, `row_count`, `position` (the column's place, from 1), `name`, `data_type`, `unit`, `non_null`, `nulls`, `min_value`, `max_value`, and its `value` in the proof row, whose number in the part is `row_number` |

- **The header's values** are written as the file has them. A field with no
  value is left out, since it proves nothing. A DLIS header is sets of objects,
  often thousands of them, so it gives one object of each set: the first of
  those with the most values. Header values come from the formats whose reader
  gives a view of the header: LAS, DLIS, LIS, SEG-Y, SEG-D, the P1 and P6
  exchange formats, ZMAP+, Irap and RMS wells. For any other format the
  metadata is the file's own and that of its data.
- **The proof row** is one row of each part: the first of the rows with the
  most values. It is the same row every time the file is read. The counts and
  extremes check each column on its own, and the row checks that the values
  still stand together.
- **`error`** says why a header or a part could not be read. It is then one row
  with nothing else of it.

To check a parse, open the file, or read it with another program, and look at
the header lines, the row, the number of rows and the least and greatest values
the metadata names. To check a copy, compare `row_count`, `non_null`, `min_value`
and `max_value` with the table's `COUNT(*)`, `COUNT(column)`, `MIN(column)` and
`MAX(column)` for the same file, and look for the proof row in it.

The files are read as a table over them reads them, with the reader options of
`--option` alone. A LAS file's declared null (such as -999.25) is a value unless
`--option blank_undefined=true`, and a LAS log carries its well header columns
unless `--option include_well_header=false`, exactly as a table over the file
has them. Use the options the files were converted with. Each part is read once
to its end, files several at once and a large file in blocks at once.

| Option | What it does |
| --- | --- |
| `--as <format>` | Take only the files of this format |
| `--parts` | Every part each file holds (a LAS 3.0 file's core, a DLIS file's frames), not only the part a table reads by default |
| `--option <key=value>` | A reader option, as `blank_undefined=true`; give it more than once for more. QC's own options are refused |
| `--hash` | The SHA-256 of each file as well, read while its parts are |
| `--no-recurse` | List only the files directly in a folder |
| `--jobs <n>` | How many files are read at once (as many as there are processors by default) |
| `--parallelism <n>` | How many blocks of one large file are read at once: a number, or `auto` (the default) |

In JSON a number is a number and a missing value is `null`; in CSV and the
table every value is text and a missing one is empty. A value longer than 1,000
characters is cut, with its length. A line on standard error, `measured:`,
counts the files, header values, parts and rows.

In DeltaForge the same run is `SSQC <zone> PATH '<path>' WITH (RESULT =
'metadata')`, and `RECONCILE = '<zone>.<schema>.<table>'` compares the files with
the Delta table they were converted into, file by file.

## The report

On a terminal the report lists the files worst first, each with its verdict and
a table of every rule it was checked against: the outcome, the rule's level, the
rule and what it checks, and how many things failed of those checked. What
failed comes first, the most severe first, and what passed last. Under the table
each failure is spelled out (what was found, what was expected, where, and how
to fix it), and the rules that could not run are named once for each reason. A
summary closes the report. A line on standard error shows how far the run is
while it checks, and once it is done names each dataset it read, with the
file's SHA-256.

JSON and CSV carry every finding kept, with the columns of the
[findings table](how-qc-works.md#findings).

## Exit status

| Status | When |
| --- | --- |
| 0 | No rule failed at or above `--fail-on` (for `metadata`: every header and part could be read) |
| 1 | One did (for `metadata`: a header or a part could not be read; its row says why) |
| 2 | The run could not be made: a path, an option, a rule pack or a dataset that is wrong, or a file that could not be checked or opened |

## In a repository of rules

```sh
ssqc rules check .
```

in its CI refuses a pack that is wrong, or a dataset that is missing or
malformed, before it reaches a delivery. A changed copy of the built-in library
is checked and run in place of the built-in one:

```sh
ssqc rules check rules --no-built-in
ssqc check ./delivery --rules rules --no-built-in --status all
```
