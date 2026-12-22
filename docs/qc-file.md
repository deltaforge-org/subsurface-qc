# The QC file

A check leaves one JSON file for each file it checked: the QC file. It opens
with the answer (the verdict, and whether the file may go on), then counts what
the tests came out as, and then lists every test that ran, each with its proof:
what was expected, and what the file holds.

It is the same file wherever it comes from:

| Where | How |
| --- | --- |
| The screen | `s` writes it beside the file checked: `well_17.las` gives `well_17.las.qc.json` |
| The command line | `ssqc check well_17.las --output well_17.las.qc.json` |
| The browser viewer | The **QC file** button |
| The service | Kept in its `results` for every file it was asked about, and in the answer to [`POST /v1/file`](service.md#can-this-file-be-processed) |

Only the last one is kept: a file checked again has its QC file written over.

A script that wants the findings as one flat list, a row for every test of every
file, names the format: `ssqc check ./delivery --format json`, to standard output
or with `--output` ([The report](command-line.md#the-report)).

## One file

```json
{
  "format": "1.0.0",
  "producer": { "name": "DeltaForge Subsurface QC", "program": "ssqc", "version": "1.8.11" },
  "file": {
    "path": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/well_17.las",
    "name": "well_17.las",
    "format": "las",
    "format_version": "2.0",
    "size": 48211,
    "modified": "2026-12-20T06:12:44Z",
    "version": "0x8DD20A1B2C3D4E5",
    "sha256": "9f2b..."
  },
  "verdict": "warnings",
  "ready": true,
  "summary": {
    "failed": 1, "critical": 0, "errors": 0, "warnings": 1, "info": 0,
    "not_checked": 0, "passed": 41, "not_applied": 12
  },
  "run": {
    "id": "4cc7cd0e-5f0e-4a1c-9a35-6f1f0f0c2b11",
    "checked_at": "2026-12-20T06:13:02Z",
    "tool": "ssqc 1.8.11",
    "rule_library": "225be9dcc4274bf689a8f22cced0eccc72e13c12",
    "own_rules": "77ab...",
    "blocks_at": "error",
    "master_data": [ { "name": "wells", "file": "/srv/qc/rules/acme/masters/wells.csv", "sha256": "c41d..." } ]
  },
  "tests": [
    {
      "test": "las.well.region",
      "title": "The well section names the province, county",
      "result": "failed",
      "level": "warning",
      "expected": "PROV, CNTY or STAT with a value",
      "actual": "none of them",
      "fix": "Add the region to the ~Well section."
    },
    {
      "test": "las.version.declared",
      "title": "The file declares its LAS version",
      "result": "passed",
      "level": "critical",
      "expected": "VERS with a value",
      "actual": "VERS = 2.0"
    }
  ]
}
```

| Key | What it is |
| --- | --- |
| `format` | The version of this format. A key added raises its second number; a key changed or taken out raises its first |
| `file` | The file checked: where it was, its name, format and size, when it was last changed, its version in its storage where the storage gives one, and the SHA-256 of its bytes. The SHA-256 says which file this is, wherever a copy of it goes |
| `verdict` | How it came out, by the worst test that failed: `valid`, `warnings`, `errors`, or `invalid` (a critical test failed); `unknown` when it could not be checked, with why in `error` |
| `ready` | Whether the file may go on: no test failed at the level in `run.blocks_at`, or above. Errors and critical failures keep a file back; warnings let it on, and are listed |
| `summary` | How many tests came out so. The tests that failed are also counted by level. `not_applied` are tests of the run that were not for this file; they are counted, not listed |
| `run` | The run that judged it: its id and time, the program, the commit of the built-in rule library, the SHA-256 of your own rules, and each register of master data read: its SHA-256, its rows, the day its data is from (`from`), when its source was last asked (`checked_at`), when it last changed (`changed_at`), and `too_old` when it was older than its rules let it be |
| `tests` | Every test that ran, those that failed first, the worst first |

A test has its id (`test`), what it checks (`title`), its `result` (`failed`,
`not_checked` or `passed`) and its `level` (`critical`, `error`, `warning` or
`info`), and what it has of these:

| Key | What it is |
| --- | --- |
| `expected`, `actual` | The proof: what the test asks for, and what the file holds |
| `where`, `failures` | The places it failed at, as many as the check lists (`--examples`), and how many there are when there are more |
| `why` | Why it could not be checked |
| `fix` | How to put a failure right |
| `dimension`, `category`, `pack`, `group`, `subgroup`, `status`, `reference` | What the rule says of itself ([Rule packs](rule-packs.md)) |

On the command line, `--fail-on warning` makes `ready` as strict as the exit
status, and `--outcomes` leaves results out of the file: `not_counted` then
names those left out.

## A folder, or several files

A check of a folder to one file opens with the summary across its files, the
same that the console prints, and then has each file's own document under
`files`, the worst first:

```json
{
  "format": "1.1.0",
  "producer": { "name": "DeltaForge Subsurface QC", "program": "ssqc", "version": "1.8.11" },
  "summary": {
    "run": "4cc7cd0e-...",
    "checked_at": "2026-12-20T06:13:02+00:00",
    "verdict": "errors",
    "files": { "checked": 36, "invalid": 0, "with_errors": 3, "with_warnings": 31, "valid": 2 },
    "groups": [
      { "group": "Standard", "tests": 48, "failed": 1, "error": 1, "passed": 47 },
      { "group": "Extended", "tests": 22, "failed": 4, "warning": 4, "passed": 18 }
    ],
    "tests": [
      { "result": "failed", "level": "error", "test": "las.curve.index_unit", "description": "The index curve declares its unit", "files": "failed in 3 of 36 files", "group": "Standard" }
    ],
    "tests_not_applied": 12
  },
  "files": [ { "format": "1.0.0", "file": { "name": "well_02.las" }, "verdict": "errors", "ready": false } ]
}
```

`verdict` is the delivery's: its worst file's, so a delivery with one file
with errors is a delivery with errors. `groups` counts each test once, by where
it stands across the files, in its group: the Standard rules of each format's
published standard, which say what must be fixed, beside the Extended ones,
which inform, and a business's own. A level is listed only where a test of the
group failed at it.

A folder always gives this shape, however many files it holds. `errors` names
the files that could not be checked, and why. The folder's document is at
format 1.1.0 since it gained `verdict` and `groups`; each file's own document
under `files` is unchanged at 1.0.0, the version of its OSDU record.

The service never answers a question about a folder with this: it lists which
files are ready and which are kept back, and leaves each file's own QC file in
its results ([What can be processed in this folder](service.md#what-can-be-processed-in-this-folder)).

## The metadata file

The metadata file answers another question than the QC file: not whether a file
is right, but whether an import of it is. It holds the key numbers to compare
with the database, the project or the table the file went into, so the import is
checked without opening the file. It is `well_17.las.metadata.json`, written by
the screen's `m`, `ssqc metadata --output` and the service.

It is one page, not a copy of the file: a log of 230 curves gives how many curves
and rows there are, the depths they cover, and the six curves that matter most.
And it has **one structure for every format**, so one process loads the metadata
of logs, seismic, models and surveys alike.

```json
{
  "format": "1.0.0",
  "producer": { "name": "DeltaForge Subsurface QC", "program": "ssqc", "version": "1.8.11" },
  "file": { "path": "...", "name": "well_17.las", "format": "las", "format_version": "2.0", "size": 482113, "modified": "2026-12-20T06:12:44Z", "sha256": "9f2b..." },
  "kind": "well log",
  "about": { "well": "A-17", "uwi": "NO 15/9-A-17", "field": "ALPHA", "log_date": "2026-11-02", "missing_value": -999.25 },
  "counts": { "curves": 24, "rows": 4021, "empty_curves": 1, "missing": 5300 },
  "ranges": {
    "depth": { "name": "DEPT", "unit": "M", "min": 1500, "max": 2112.6, "step": 0.1524 }
  },
  "items": [
    {
      "type": "curve", "name": "GR", "unit": "GAPI", "values": 3894, "missing": 127, "min": 4.1, "max": 188.9, "mean": 67.21408816,
      "proof": [
        { "at": { "depth": 1512.3 }, "value": 45.02 },
        { "at": { "depth": 1809.0 }, "value": 88.1 },
        { "at": { "depth": 2105.7 }, "value": 52.6 }
      ]
    }
  ],
  "curves": [
    { "name": "DEPT", "unit": "M", "values": 4021, "sum": 7311238.2 },
    { "name": "GR", "unit": "GAPI", "values": 3894, "sum": 261731.6593 }
  ]
}
```

| Section | What it says | Its shape |
| --- | --- | --- |
| `producer` | The program that wrote it: DeltaForge Subsurface QC (`ssqc`) and its version | as in the QC file |
| `file` | Which file: its path, name, format, size, when it was written, and its SHA-256 when the check takes it | as in the QC file |
| `kind` | What it is: `well log`, `seismic`, `surface`, `raster`, `reservoir model`, `simulation output`, `simulation input`, `survey positions`, `bin grid`, `raw navigation`, `ground investigation`, `features` or `wellsite document` | a word |
| `errors` | What could not be read, and why | a list of sentences |
| `about` | What the file is of: its well, survey, project, coordinate system, dates, and the value it writes for no value (`missing_value`) | a value by its name |
| `counts` | How many: curves, rows, traces, cells, active cells, lines, points, holes | a whole number by its name |
| `ranges` | What it covers: a depth, a time, inlines and crosslines, an easting | `name`, `unit`, `min`, `max`, `step` (or `min_step` and `max_step` where the spacing varies) and `count` (how many different ones), by what it is along |
| `parts` | What it is divided into: the frames of a DLIS file, the lines of a survey, the groups of an AGS file, the first ten of them | `type`, `name`, `rows`, and where it begins and ends (`from`, `to`) |
| `items` | Its key values, six at the most | `type`, `name`, `column` (the table's column, where that is not the name in lower case: the second of two curves called GR is `gr_2`), `part` (where the file has several), `unit`, `values`, `missing`, `not_finite` (how many of the values are NaN or infinity: a table counts them, and they are in no `min`, `max`, `mean` or `sum`), `min`, `max`, `mean`, `rms` (an amplitude's), and `proof` |
| `curves` | Every curve of a log on its own, the index too: how many rows hold a value of it, and the sum of its values. A difference after an import names the curve that went wrong | `name`, `column`, `part`, `unit`, `values`, `not_finite`, `sum` (none for a curve of words or wave forms) |

A section with nothing to say is left out, and so is a key: a file with one log
has no `parts`, and a value of words no `min`. A name QC gives is a key
(`counts.traces`); a name the file gives is a value (`"name": "GR"`), so the keys
are the same few in every file. A key has one type wherever it stands.

**The proof** of an item is three of its values, the first, the middle and the
last there are, each with where it is (`at`). They are the same every time the
file is read. A number is in `value`, words in `text`. Where a value is, `at`
says by what places a value of the format:

| Format | The key items (`type`) | Where a proof is (`at`) |
| --- | --- | --- |
| LAS, DLIS, LIS, WITSML logs, RMS wells | `curve`: gamma ray, deep resistivity, density, neutron, sonic and caliper; where a log has fewer of them, porosity, saturation, permeability, the survey or the drilling curves | `depth`, `time`, `date_time` or `row` |
| SEG-Y, SEG-D, ZGY, VDS, SGZ | `amplitude`, with its RMS; the proof is the strongest sample of three live traces | `trace`, `sample`, and `inline`, `crossline`, `shot`, `cdp`, `channel`, `x`, `y` as the file has them |
| Irap, ZMAP+ | `surface` | `row`, `column`, `x`, `y` |
| GeoTIFF | `band`: the first three bands of the first image | `row`, `column`, `x`, `y` |
| GRDECL, ROFF | `property`: porosity, net to gross, permeability, then saturation and regions | `i`, `j`, `k` |
| ECLIPSE output | `array`: the same properties, then pore volume, depth, pressure and saturations | `step` (the report step) and `element` |
| ECLIPSE decks | `keyword`: the same properties | `file_line` and `item` |
| RESQML | `property` or `array`, by title | `index_1` to `index_4` |
| P1 positions | `coordinate`: easting, northing and water depth | `line` and `point` |
| P6 bin grids | `coordinate`: easting and northing | `bin_i`, `bin_j` |
| P2 raw navigation | `record`: the commonest records | `file_line` and `field` |
| AGS4 and AGS3 | `heading`: final depth, ground level, position, strata base, sample depth | `hole` and `row` |
| Shapefile | `attribute`: the first attributes | `row` |
| Other WITSML documents | `field`: measured depth, vertical depth, inclination, azimuth, water depth | `row`, and `depth` or `name` |

A file that has none of its format's key items by name gives its first ones
instead. Rows, traces, cells and columns are counted from 1. `missing_value` is
what the file writes where there is no value: such a value is counted as
missing, and is never an item's least value. An import whose least value is
-999.25 took the marker for a reading.

To check an import, compare the counts and ranges, then each curve's count and
sum, then each item:

```sql
SELECT COUNT(*), COUNT(gr), SUM(gr) FROM well_17;           -- rows, and GR's values and sum
SELECT MIN(gr), MAX(gr), AVG(gr) FROM well_17;              -- an item's min, max and mean
SELECT gr FROM well_17 WHERE dept = 1809.0;                 -- 88.1, a proof
```

A sum and a mean are written to ten significant digits: databases add numbers in
different orders, so the last digits of theirs may differ. Compare them to ten
digits.

To load the metadata of many files, read the documents as JSON and unnest
`parts`, `items`, `items[].proof` and `curves`: five tables, the same for every
format.
Several files written at once give `{ "format": "1.0.0", "files": [ ... ] }`,
each as above. For every curve and column of a file, use the list that
[`ssqc metadata`](command-line.md#the-metadata-of-a-file) writes without
`--output`.

## The QC file in OSDU

A file that fails never reaches OSDU: it stays with the pipeline until it is
put right. For a file that is loaded, the QC file is quality assurance. It
proves that this file was validated before it was loaded: which bytes, by which
rules, against which master data, every test that ran with its proof, and the
warnings it was let on with.

[`schemas/osdu/QualityAssurance.1.0.0.json`](../schemas/osdu/QualityAssurance.1.0.0.json)
is an OSDU schema for it: a work product component named `QualityAssurance`,
whose `data` block is the QC file as it stands. The tests are an indexed list,
so a search finds the files a test let on with a warning.

1. Register the schema once in each data partition, with the Schema service.
   Its kind is `deltaforge:qc:work-product-component--QualityAssurance:1.0.0`.
   Put your own authority and source in place of `deltaforge:qc` when your
   platform keeps schemas under its own; the rest stays as it is.
2. After the pipeline has loaded a file that is ready, it stores one record
   more. The `data` is the QC file, with `EvaluatedRecordID` added: the record
   that was loaded from the file.

```json
{
  "kind": "deltaforge:qc:work-product-component--QualityAssurance:1.0.0",
  "acl": { "owners": ["data.default.owners@acme.example"], "viewers": ["data.default.viewers@acme.example"] },
  "legal": { "legaltags": ["acme-public-usa"], "otherRelevantDataCountries": ["US"] },
  "data": {
    "EvaluatedRecordID": "acme:work-product-component--WellLog:well-17:1734675182000000",
    "format": "1.0.0",
    "file": { "name": "well_17.las", "sha256": "9f2b..." },
    "verdict": "warnings",
    "ready": true
  }
}
```

`EvaluatedRecordID` has the name that the standard `DataQuality` record gives
the same link, so both are found by it. A platform that takes standard schemas
only can store the standard `DataQuality` record with its counts from
`summary`, and the QC file as a dataset beside it.
