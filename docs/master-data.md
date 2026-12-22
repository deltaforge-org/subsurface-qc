# Master data

A file can be well formed and still wrong: a log for a well that is not in the
well master, a kelly bushing 30 m from where the master says it is, a curve
mnemonic no dictionary knows. Master data is how a rule pack holds a delivery to
what a business already knows.

QC needs no database or platform for it. Master data is a flat file kept with
the rules: one row a record, one column a value. QC reads each file a run's
rules use once, whole, into memory, and rules refer to it by name:

| You want | Write |
| --- | --- |
| A value of the file to be one of a dataset's column | `dataset: wells.UWI` where a list of values goes (`header_field_in`, `value_in`, `value_not_in`, a file name capture, a `when`) |
| The columns of a log to be the curves of a dictionary | `columns_allowed` with `dataset: curves.MNEMONIC` |
| The file to find its row of a dataset | a lookup under `lookups`, and a rule of kind `lookup_found` |
| The file to agree with its row: elevations, names, operators, depths | a rule of kind `assert` whose `that` reads `$lookup.<lookup>.<column>` |
| A rule to apply only to some records: offshore wells, one field | a `when` that reads `$lookup.<lookup>.<column>` |

## A complete example

```text
my-rules/
  acme.yaml
  masters/
    wells.csv
    curves.csv
```

`masters/wells.csv`:

```text
UWI,WELL_NAME,FIELD,KB_M,TD_M,OFFSHORE,STATUS
XX 1/1-A-1,A-1,ALPHA,25.0,3120,Y,ACTIVE
XX 1/1-A-2,A-2,ALPHA,25.0,2875,Y,ACTIVE
XX 2/4-B-1,B-1,BRAVO,12.5,1990,N,PLUGGED
```

`acme.yaml`:

```yaml
pack: acme
formats: [las]
parameters:
  kb_tolerance:
    default: 0.1
    description: How far the kelly bushing may be from the well master, in metres
datasets:
  wells:
    file: masters/wells.csv
    description: The well master, one row a well
    key: UWI
    null_values: ['NULL', 'N/A']
  curves:
    file: masters/curves.csv
    columns: [MNEMONIC, UNIT]
lookups:
  well:
    dataset: wells
    find_by:
      - UWI = $header.well.UWI
      - WELL_NAME = $header.well.WELL and FIELD = $header.well.FLD
    where: STATUS != "PLUGGED"
    ignore_separators: true
rules:
  - id: acme.well.known
    title: The well is an active well of the well master
    severity: error
    category: business
    dimension: consistency
    remediation: Correct the UWI, or ask for the well to be added to the well master
    check: { kind: lookup_found, lookup: well }

  - id: acme.well.elevation
    title: The kelly bushing is where the well master says
    severity: warning
    category: business
    dimension: accuracy
    when: 'not empty($header.parameter.EKB)'
    check:
      kind: assert
      that: 'abs(metres($header.parameter.EKB, $unit.parameter.EKB) - $lookup.well.KB_M) <= $param.kb_tolerance'

  - id: acme.well.depth
    title: The log stops above the well's total depth
    severity: error
    category: business
    dimension: consistency
    check:
      kind: assert
      that: 'metres($header.well.STOP, $unit.well.STOP) <= $lookup.well.TD_M'

  - id: acme.well.drill_floor
    title: An offshore well declares its drill floor elevation
    severity: warning
    category: business
    dimension: completeness
    when: '$lookup.well.OFFSHORE = "Y"'
    check:
      kind: assert
      that: 'not empty($header.parameter.EDF)'

  - id: acme.curves.known
    title: Every curve is in the curve dictionary
    severity: warning
    category: data
    dimension: conformity
    check: { kind: columns_allowed, dataset: curves.MNEMONIC }
```

```sh
ssqc check ./delivery --rules ./my-rules
ssqc rules check ./my-rules
```

`rules check` reads every dataset the rules use, so a master data file that is
missing or malformed is found before any delivery is. The folder goes into your
rules repository as it is, master data and all, and everyone who checks with the
repository has both ([Keeping master data current](#keeping-master-data-current)).

## Datasets

A pack declares its datasets under `datasets`, each by the name rules read it by:

| Key | Type | Required | Default | Meaning |
| --- | --- | --- | --- | --- |
| `file` | text | yes, or `delivery` | | The file, relative to the rule file that declares it, with `/` between folders. It is below that file's folder: an absolute path, a drive, a URL or a `..` is refused, so master data travels with the rules and a run reads nothing outside them. Its extension is `.csv`, `.tsv`, `.tab`, `.txt`, `.json`, `.ndjson` or `.jsonl`, whatever `format` says: QC reads master data of these types alone |
| `delivery` | mapping | yes, or `file` | | Instead of a file, the files of the run itself, a row for each key they give ([A dataset made of the delivery](#a-dataset-made-of-the-delivery)) |
| `format` | `csv`, `tsv`, `json` or `ndjson` | no | from the extension | How the file is written. The extension says when it is `.csv`, `.tsv` or `.tab`, `.json`, `.ndjson` or `.jsonl` |
| `delimiter` | one character | no | `,` | The character between the values of a CSV row: `;`, `\|`, or `tab`. Not for TSV or JSON |
| `encoding` | text | no | `utf-8` | The file's text encoding, by its WHATWG label: `utf-8`, `windows-1252`, `iso-8859-1`, `utf-16le` and the rest. A byte order mark wins over it. Bytes that are not text in the encoding are refused, never replaced |
| `key` | a column, or a list | no | none | The columns that name one row: every row has a value in each, and no two rows the same values in all of them, or the dataset is refused when it is read |
| `columns` | a list | no | every column | The columns the file must hold, and the only ones rules may name. Only these and the key are kept in memory |
| `null_values` | a list of texts | no | none | Values that are no value, besides an empty one, compared with the space around them trimmed and case ignored. Quote them in YAML: `['NULL', 'N/A', '-999.25']` |
| `fetch` | mapping | no | none | The script that brings the file up to date in the rules repository ([The script](#the-script)). A check never runs it |
| `max_age` | text | no | none | How long ago its source may last have been asked: `48h`, `7d` ([How old it may be](#how-old-it-may-be)). For a dataset with `fetch` |
| `description` | text | no | | What the dataset holds, for whoever reads the pack |

Dataset names are letters, digits, `_` and `-`, and are one space across every
pack of a run: a pack's rules read another pack's dataset by its name. Two packs
that declare one name differently are refused. A pack spread over several files
may declare a dataset in any one of them, or the same in several.

### The file

- **CSV and TSV** (RFC 4180): the first row names the columns; a value may be
  quoted, and a quoted value may hold the delimiter, a quote written twice, or a
  line end. Every row has as many values as the first row names columns, or the
  dataset is refused naming the line.
- **JSON**: an array of objects, one a row, its keys the columns. A key that
  first appears in a later row is a column, empty on the rows before it.
- **NDJSON**: one object a line; a blank line is no row.
- A JSON value is text as it is written: a number as its digits, `true` and
  `false` as those words, `null` as no value. A nested object or list is
  refused, naming the row and the key: flatten it in whatever writes the file.
- Every value is kept as text, with the space around it trimmed. An empty value,
  or one of `null_values`, is no value.
- Column names are matched ignoring case and the space around them. A file that
  names a column twice (ignoring case), or a column with no name, is refused.
- A dataset is at most 1 GiB. It is held in memory whole, so one larger is to be
  cut down to the records a delivery is checked against.

A dataset kept as a `.json` file inside a folder of rules is listed with the
rule files. It holds no pack, and QC knows it as data because a pack declares
it; `rules check` lists it as a dataset.

### Read once, only when used

A run reads a dataset only when a rule it runs reads it, directly or through a
lookup, and reads it once however many formats and files the run checks. A rule
left out by `--test`, `--group`, `--status` or its severity costs nothing. Every
run says what it read and its SHA-256, so findings can be tied to the master
data they were judged against:

```text
dataset: wells: 1204 rows, 7 columns, from my-rules/masters/wells.csv (sha256 3f9a1c0e2b7d); from 2026-12-20 06:00 UTC
```

## Lookups

A lookup finds a file's row of a dataset once, before the file's rules are
decided, and every rule that reads the row sees that one row.

| Key | Type | Required | Default | Meaning |
| --- | --- | --- | --- | --- |
| `dataset` | text | yes | | The dataset the row is found in |
| `find_by` | an expression, or a list | yes | | The lines that find the row, tried in order. Each line compares columns of the dataset with values of the file: `UWI = $header.well.UWI`, several joined by `and` |
| `where` | an expression | no | every row | The rows that count: a condition on the dataset's columns, as `STATUS != "PLUGGED"` |
| `case_sensitive` | true or false | no | `false` | Match each value only as written: for codes whose case tells rows apart |
| `ignore_separators` | true or false | no | `false` | When neither the value as written nor ignoring case finds a row, match ignoring every run of what is not a letter or a digit: for names, never codes |
| `description` | text | no | | What the lookup finds |

Lookup names are letters, digits, `_` and `-`, one space across every pack of a
run, as datasets are.

### How a row is found

1. The lines are tried in order. A line any of whose values the file does not
   give (an empty header field, a capture that does not match) is passed over.
2. A line's values are trimmed and matched as text, never as numbers:
   - **as written**;
   - else, unless `case_sensitive`, **ignoring case**;
   - else, with `ignore_separators`, **ignoring separators**: letters and digits
     are kept in order, lower case, and every run of anything else counts as
     one separator, so `WB A-12 ST2`, `WB_A_12_ST2` and `wb-a-12-st2` are one
     value, while `WBA12ST2` is another.
3. The first step that finds a row decides. One row is found. Several rows at
   that step are several, never one of them: the line has not found its row.
4. The first line that finds exactly one row wins, even after a line that found
   several.
5. Otherwise the lookup found several rows (when a line did), or none.

A row with no value in a column a line compares has no key for that line.

### What a lookup comes to

| The lookup | `lookup_found` | A rule that reads `$lookup.<lookup>.<column>` |
| --- | --- | --- |
| found one row | `pass`, saying where: `UWI 'XX 1/1-A-1', at line 2 of dataset 'wells' on the rows where STATUS != "PLUGGED", as written` | is decided against that row |
| found no row | `fail`, naming every value tried, and the nearest values of the key as an example: `nearest: XX 1/1-A-1` | `not_applicable`: the miss is reported once, by `lookup_found` |
| found several rows | `fail`, listing where they are | `not_evaluated` |
| had nothing to find by: the file gives no line all its values | `not_applicable`, naming what the file does not give | `not_applicable` |
| read the header of a file whose header could not be read | `not_evaluated` | `not_evaluated` |

A column a rule reads that the lookup's dataset does not have is refused when
the rules are compiled, naming the rule and the dataset's columns.

## Lists from a dataset

Wherever a check takes a list of values (`in`, `vocabulary`), it takes a
dataset's column as well, beside them or instead:

```yaml
check:
  kind: header_field_in
  field: { section: well, name: FLD }
  in: [UNKNOWN]
  dataset: { name: wells, column: FIELD, where: 'STATUS = "ACTIVE"' }
```

`dataset` is written `name.column` (`wells.FIELD`: a dataset's name holds no
dot, so everything after the first one is the column), or as a mapping with
`name`, `column` and a `where`. It is read by `header_field_in`, `value_in`,
`value_not_in`, `columns_allowed`, a capture of `file_name_matches`, and a `when`
on a field or a capture. Values match as the rest of a list does: ignoring case
unless `case_insensitive: false`, and as numbers where both read as numbers.

## A dataset made of the delivery

A file is checked on its own, so a rule about one file cannot see what the
others of the same well say. A dataset made of the delivery can: instead of
a `file` it names a key, an expression over what one file says of itself, and
facts, each an expression over that one file alone: what it says of itself,
and where a fact reads it, its data. The run makes the dataset from its own
files before their rules are decided. The files that give the same key are
one row: the key, `files` (how many they are) and each fact, kept as the pack
says. Rules then read it through a lookup, as they read master data.

```yaml
datasets:
  wells_delivered:
    description: The wells of the logs checked together
    delivery:
      formats: [las]
      by: { uwi: 'nullif($header.well.UWI, $header.well.NULL)' }
      facts:
        ground_min: { value: "convert(number($header.EGL), $unit.EGL, 'm')", keep: min }
        ground_max: { value: "convert(number($header.EGL), $unit.EGL, 'm')", keep: max }
        driller_td: { value: "convert(number($header.TDD), $unit.TDD, 'm')", keep: max }
lookups:
  same_well:
    dataset: wells_delivered
    find_by: uwi = nullif($header.well.UWI, $header.well.NULL)
rules:
  - id: acme.well.one_ground_level
    title: The logs of a well agree on its ground elevation
    severity: warning
    category: header
    dimension: consistency
    when: $lookup.same_well.files > 1 and not empty($lookup.same_well.ground_max)
    check: { kind: assert, that: '$lookup.same_well.ground_max - $lookup.same_well.ground_min <= 0.5' }
```

| Key | Type | Required | Meaning |
| --- | --- | --- | --- |
| `formats` | a list of formats | no | The formats whose files make it; every format of the run when none |
| `by` | mapping | yes | The key: one column, and its value for a file as an expression over what the file says of itself |
| `facts` | mapping | no | The facts, each a column, each a mapping of the keys below |

A fact:

| Key | Type | Required | Meaning |
| --- | --- | --- | --- |
| `value` | expression | yes | Its value for a file: what the file says of itself, `$header`, `$unit` and `$file`, and its data, `$stat` and `unitOf` ([A fact over a file's data](#a-fact-over-a-files-data)) |
| `keep` | word | yes | What is kept of the values of the files of one key (below) |
| `part` | mapping | no | The part whose rows the value's `$stat` and `unitOf` read, as an `assert`'s `part` is written: the reader options that read it alone, such as `{ header_lines: 'true' }`. The part the format reads by default when not given; refused on a value that reads neither |
| `description` | text | no | What it is |

What a fact keeps of the files of one key, which are taken in path order:

| `keep` | The row holds |
| --- | --- |
| `first` | The value of the first file that gives one |
| `last` | The value of the last file that gives one |
| `min` | The least of the values that are numbers |
| `max` | The greatest of the values that are numbers |
| `sum` | The sum of the values that are numbers |
| `mean` | The mean of the values that are numbers |
| `count` | How many files give a value |
| `distinct` | How many different values they give: numbers by their value, text with case and the runs of space in it ignored |
| `values` | The different values, as the first file to give each wrote it, with `; ` between them |

`min`, `max`, `sum` and `mean` pass over a value that is text and not a
number, as every one of them passes over no value. A sum and a mean are worked
out as `+` and `/` work them out: exactly while the values are decimals as
written (`0.1` and `0.2` sum to `0.3`), and with no value when there are no
numbers, or when the sum is past the largest number a value holds.

The key reads what a file says of itself: `$header`, `$unit` and `$file`,
through the format's own header view as a header rule reads them. Neither the
key nor a fact reads a lookup, a parameter or a row of a part (`previous`, or a
bare column). A dataset whose facts read only what each file says of itself
costs a pass over the headers and no more. A key is matched with the space
around it trimmed and case ignored (`NO 15/9-F-11` and `no 15/9-f-11` are one
well), and the row keeps the first file's spelling. A file that gives no key
is in no row, so a rule that looks it up does not apply to it. A fact a file
cannot give (it has no such field, a unit QC does not know, a part it does not
hold or cannot read to its end) is no value for that file. The run records the
dataset as it records master data, its file named `the delivery: 12 files of
las` and the SHA-256 of the rows it was made of.

### A fact over a file's data

A fact may also read the data of a part of the file, as an `assert` does: the
statistics of its columns, `$stat.<column>.<statistic>` (`first`, `last`,
`min`, `max`, `count`, `nulls`, `sum`, `mean`), how many rows it has,
`$stat.rows`, and the unit a column declares, `unitOf(column)`. The column is a
name, or a selector of one column such as `` `$first` `` or
`` `$mnemonic:INCL` `` ([Statistics of a part](expressions.md#statistics-of-a-part)).
So a dataset can hold what the logs of a well read, for a rule on another file
of the well to be held to: here a file that declares the well's total depth is
held to the deepest reading of every log of the well, the logs in metres or in
feet alike.

```yaml
pack: acme
formats: [las]
datasets:
  wells_logged:
    description: How deep the logs of each well of the delivery read
    delivery:
      formats: [las]
      by: { uwi: '$header.well.UWI' }
      facts:
        deepest: { value: "convert($stat.$first.max, unitOf(`$first`), 'm')", keep: max }
        readings: { value: '$stat.GR.count', keep: sum }
        header_lines: { value: '$stat.rows', keep: sum, part: { header_lines: 'true' } }
lookups:
  same_well:
    dataset: wells_logged
    find_by: uwi = $header.well.UWI
rules:
  - id: acme.well.td_below_every_log
    title: The total depth a file declares is no shallower than any log of its well reads
    severity: error
    category: data
    dimension: consistency
    when: not empty($header.parameter.TDD) and not empty($lookup.same_well.deepest)
    check:
      kind: assert
      that: "convert(number($header.parameter.TDD), $unit.parameter.TDD, 'm') >= $lookup.same_well.deepest"
```

Each part the facts read is read once a file, in one pass, however many facts
read it, and its statistics are gathered as an `assert` gathers them: a value
that is null, a number that is not a number and text that is only space are no
value, and a log's declared null is read as no value. A part is read only for
a dataset whose facts read one, so a dataset of facts over the headers alone
costs a pass over the headers and no more. A fact over a part the file does not hold
is no value for that file. When the part cannot be read to its end (a row its
reader refuses), a fact that reads its rows is no value for that file, so a
log read halfway never gives a deepest reading short of its real one; a fact
that reads only what the part's columns declare, `unitOf`, still has its
value. Reader options the format's reader refuses in a `part` are the pack's
error, found before any file is read, as they are for a rule.

A delivery is what one run checks: the files of the folder `ssqc check` is
given, or of the path an `SSQC` statement names. A rule that compares a file
with the others of its well therefore needs them checked together.

## Keeping master data current

The master data is kept in the rules repository, beside the rules that read it,
and it goes wherever the rules go: a check brings both together. So whoever
checks a file has nothing to do first, and a check never runs a script.

```text
the well register's API
        │  once a day, the repository's own job: ssqc master-data update
        ▼
your rules repository:  rules/acme.yaml  rules/masters/wells.csv  rules/masters/.master-data.json
        │  before a check, when there is something new
        ▼
every desktop and the QC service
```

Each result says the day its master data is from: the screen's heading, the
browser page, the report and the [QC file](qc-file.md).

### The job

One job of the rules repository keeps its registers up to date. A ready one for
GitHub Actions is [examples/github/master-data.yml](../examples/github/master-data.yml):
copy it to `.github/workflows/` of your rules repository, name your folder and
your secrets in it, and choose its hours. It runs:

```sh
ssqc master-data update ./rules
```

which runs the script of every dataset that names one, holds what it brought to
what the dataset must be, puts it in the file's place, and writes
`.master-data.json` beside it. The job then runs `ssqc rules check` and commits
both. `--only wells,curves` updates some, and `--python <program>` names the
Python the scripts run with (`python3`, and `python` on Windows). It prints a
line for each register and ends with status 1 when one could not be updated; the
others are updated all the same.

On a branch that only takes pull requests, let the job's GitHub App or account
pass the rule, or have the job open a pull request with what changed.

A register with no script is kept by hand: change the file in the repository.
The job notes the day it first saw the new version.

The day is held to the file's exact bytes. If anyone works in the repository on
Windows, keep Git from changing the line ends of the registers, which would look
like a change by hand: a line `rules/masters/* -text` in `.gitattributes`.

### The script

A dataset names its script with `fetch`:

```yaml
datasets:
  wells:
    file: masters/wells.csv
    key: UWI
    max_age: 48h
    fetch:
      run: scripts/fetch_wells.py
      timeout: 300
      env: [WELLS_API_URL, WELLS_API_TOKEN]
```

| Key | Type | Required | Default | Meaning |
| --- | --- | --- | --- | --- |
| `run` | a script, or a list of it and its arguments | yes | | A Python script (`.py`), relative to the rule file as `file` is, and below its folder. Arguments are passed as written. `python` may be written before it |
| `timeout` | seconds, 1 to 86400 | no | 600 | How long it may take. Past it the script is stopped, and the file kept as it was |
| `env` | a list of names | no | none | The environment variables passed to it: the names of its credentials, never their values |
| `max_shrink` | a number, 0 to 1 | no | 0.2 | The share of its rows a new version may lack of the one before it |

Only a Python script that is itself a file of the rules folder runs. Another
program, code written in the rule file (`python -c ...`), a module, and a path
that leads out of the folder, through a link too, are refused. Who can change
what runs is therefore who can change the rules repository, and its reviews
cover both.

The script runs in the folder of the rule file that declares the dataset, with
these environment variables:

| Variable | Holds |
| --- | --- |
| `QC_DATASET_NAME` | The dataset's name |
| `QC_DATASET_FILE` | The dataset's file, as it is now (it may not exist yet) |
| `QC_DATASET_DATE` | The day the data of that file is from, as `2026-12-20T06:00:00Z`; not set when it is not known |
| `QC_DATASET_OUT` | Where to write a new version |
| `QC_DATASET_FORMAT` | `csv`, `tsv`, `json` or `ndjson` |
| `QC_DATASET_DATE_OUT` | Where the script may write the day the new data is from: a date (`2026-12-20`), or a time (`2026-12-20T06:00:00Z`). Without it, the day is when the script ran; a script that gave a day and then finds nothing new keeps it |

and nothing else of the environment but what a program needs to start: `PATH`,
the system's own variables (`SYSTEMROOT`, `COMSPEC` and the like on Windows),
the temporary folder, the home folder, the locale, and the names in `env`.

| The script | What becomes of the register |
| --- | --- |
| ends with status 0 and writes nothing | `current`: its source has nothing new. The file stays, and the day it was confirmed is noted |
| ends with status 0 having written `QC_DATASET_OUT` | `updated`: the new version takes the file's place, once it reads as the dataset, holds rows, and has not lost more of them than `max_shrink` (a loss of five rows or fewer is always let through) |
| writes something else: not the dataset, no row, or too few | `refused`, with why. The file stays |
| ends with any other status, or is not done within `timeout` | `failed`, with the end of what it wrote to standard error. The file stays |

So an API that answers with nothing, or with half of its wells, never takes the
place of a good register. When wells did go, raise `max_shrink` for that run.

A script, for one:

```python
import csv, email.utils, json, os, sys, urllib.error, urllib.request
from datetime import datetime

request = urllib.request.Request(os.environ["WELLS_API_URL"])
request.add_header("Authorization", "Bearer " + os.environ["WELLS_API_TOKEN"])
known = os.environ.get("QC_DATASET_DATE")
if known:
    since = datetime.fromisoformat(known.replace("Z", "+00:00"))
    request.add_header("If-Modified-Since", email.utils.format_datetime(since, usegmt=True))
try:
    response = urllib.request.urlopen(request, timeout=120)
except urllib.error.HTTPError as error:
    if error.code == 304:
        sys.exit(0)  # nothing new: the register stays as it is
    raise
wells = json.load(response)["wells"]
columns = ["uwi", "name", "field", "kb_m", "td_m", "status"]
with open(os.environ["QC_DATASET_OUT"], "w", newline="", encoding="utf-8") as out:
    writer = csv.writer(out)
    writer.writerow(["UWI", "WELL_NAME", "FIELD", "KB_M", "TD_M", "STATUS"])
    for well in wells:
        writer.writerow([well.get(column, "") for column in columns])
changed = response.headers.get("Last-Modified")
if changed:
    with open(os.environ["QC_DATASET_DATE_OUT"], "w", encoding="utf-8") as out:
        out.write(email.utils.parsedate_to_datetime(changed).isoformat())
```

### How old it may be

`max_age` says how long ago a dataset's source may last have been asked: `90m`,
`48h`, `7d` or `2w`. It is of a dataset with a script. Past it:

- **On a desktop** the check runs, and says the master data is older than it may
  be: in the heading, on standard error, and in the QC file (`too_old`).
- **In the service** no new file is judged: it is answered `retry`, with why, until
  the repository has the register current. A file that was judged before by the
  same data keeps its answer.

Without `max_age` nothing is held back, and each result still says the day.

### What is there, and how current

```sh
ssqc master-data list
```

lists every register the rules read: its state, the day its data is from, when
its source was last asked and when it last changed. With no path it reads the
rules of your configuration, so it shows what your checks judge by; with a path,
those rules. It ends with status 1 when a register is missing, cannot be read or
is too old. The service answers the same at
[`GET /v1/master-data`](service.md#master-data).

| State | Meaning |
| --- | --- |
| `current` | Its script last ended well, or it is kept by hand |
| `update failed` | Its last update did not end well; the version before it is used |
| `too old` | Its source was last asked longer ago than `max_age` |
| `changed by hand` | Its file was changed since it was last recorded, so nothing says which day it is from |
| `not dated` | Nothing was recorded of it yet: run `ssqc master-data update` in the repository |
| `missing`, `unreadable` | Its file is not there, or is not the dataset; the message says where it belongs in the repository |

### When a register is missing

`ssqc rules check` refuses rules whose master data is not there, so run it on
every change to the repository, and nothing incomplete goes live. The service
never serves such rules: the last good ones stay. A check that meets one all the
same stops, and names the file and the page of the repository it belongs on.

DeltaForge's `SSQC` statement reads the dataset's file in the zone as it is, and
runs no script either.
