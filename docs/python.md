# Python

The `deltaforge-subsurface-qc` package runs QC from Python. Each wheel carries
the signed `ssqc` program of its release, and the functions run that program
and read what it writes. A check from Python therefore gives the same
findings as [the command line](command-line.md) and [the service](service.md).

```sh
pip install deltaforge-subsurface-qc
pip install "deltaforge-subsurface-qc[pandas]"   # with DataFrame output
```

| Platform | Wheel |
| --- | --- |
| Linux x86-64 | glibc 2.35 or later: Ubuntu 22.04, Debian 12, RHEL 10 and later |
| Windows x64 | Windows 10 and later |
| macOS | arm64 and x64, in the releases built for macOS |

Python 3.9 or later. The package needs nothing else; pandas only for
`to_pandas()`. Installing it also puts the `ssqc` command on the PATH of the
environment, the same program as the release archives
(`python -m deltaforge_subsurface_qc` runs it too).

```python
import deltaforge_subsurface_qc as qc

result = qc.check("./delivery", rules="./my-rules")

for path, verdict in result.files.items():     # worst first
    print(verdict, path)
for finding in result.failures:
    print(finding["file_path"], finding["rule_id"], finding["message"])

frame = result.to_pandas()                      # one row per rule per file
```

## `check`

```python
qc.check(*paths, rules=(), packs=None, groups=None, subgroups=None, tests=None,
         exclude=None, status=None, min_severity=None, built_in=True,
         parameters=None, read_as=None, outcomes=None, examples=None,
         recurse=True, fail_on="error", jobs=None, parallelism=None,
         fetch=True, timeout=None) -> CheckResult
```

Checks files, and the files of folders, against the rule packs. `paths` are
given one by one or as one list. Each argument is an option of `ssqc check`:

| Argument | Option | What it does |
| --- | --- | --- |
| `rules` | `--rules` | A rule file or folder, or a list of them, run beside the built-in library |
| `packs` | `--packs` | The packs to run: `all` (the default) or pack names |
| `groups`, `subgroups` | `--group`, `--subgroup` | Only the rules of these groups and subgroups |
| `tests`, `exclude` | `--test`, `--exclude` | Only these rule ids, or not these; an id may end in `*` |
| `status` | `--status` | `active` (the default), `inactive`, `development`, or `all` |
| `min_severity` | `--min-severity` | Only the rules of this severity or above |
| `built_in=False` | `--no-built-in` | Leave the built-in library out |
| `parameters` | `--set` | Rule parameters by their full names: `{"las.depth_tolerance": 0.01}`; a value may be a number, text, a boolean or a list |
| `read_as` | `--as` | Take only the files of this format |
| `outcomes` | `--outcomes` | Only the findings of these outcomes, as `["fail"]` |
| `examples` | `--examples` | How many places a failing rule lists |
| `recurse=False` | `--no-recurse` | Do not check the folders below the paths |
| `fail_on` | `--fail-on` | The severity at which `exit_code` is 1 |
| `jobs`, `parallelism` | `--jobs`, `--parallelism` | How many files are checked at once, and how many blocks of one large file are read at once (a number, or `auto`) |
| `fetch=False` | `--no-fetch` | Read each dataset's file as it is, without its fetch program |
| `timeout` | | Seconds the check may take; past it, `QcError` |

A list of names is given as a Python list or as one text with commas between
the names. A name in a list may not hold a comma (`ValueError`).

### `CheckResult`

| Field | What it holds |
| --- | --- |
| `findings` | A list of dicts, one per rule per file, with the keys of `qc.COLUMNS` in that order ([the findings table](how-qc-works.md)) |
| `exit_code` | 0 when no rule failed at or above `fail_on`, 1 when one did, 2 when a file could not be checked |
| `ok` | `exit_code == 0` |
| `files` | Each file checked and its verdict (`invalid`, `errors`, `warnings` or `valid`), worst first |
| `failures` | The findings whose outcome is `fail` |
| `summary` | The line of counts: files, verdicts, findings and outcomes |
| `errors` | The files that could not be checked, and why |
| `skipped` | The files of the paths that were not checked, and why |
| `datasets` | The master data the findings were judged against: each dataset's rows, columns, file and SHA-256 |
| `to_pandas()` | The findings as a DataFrame, its columns those of `qc.COLUMNS` |

A run that cannot be made at all (a path that is not there, an option, or a
rule pack that is wrong) raises `qc.QcError` with the program's own message,
the one `ssqc` prints. A file that could not be checked does not raise: it is
in `errors`, and `exit_code` is 2.

## `stats` and `proof`

What the files hold, measured as a table over them reads them, so a copy of
them (a table in a lake) can be held to the files themselves. No rule runs.

```python
measured = qc.stats("./delivery", options={"blank_undefined": True})
for row in measured.rows:
    print(row["file_path"], row["column_name"], row["row_count"], row["non_null"],
          row["min_value"], row["max_value"])

sample = qc.proof("./delivery", rows=10)
frame = sample.to_pandas()          # with the [pandas] extra
```

| Function | Command | Arguments |
| --- | --- | --- |
| `qc.stats(*paths, ...)` | `ssqc stats` | `read_as`, `parts` (every part each file holds), `hash` (each file's SHA-256), `options` (reader options, the ones the files were converted with), `recurse`, `jobs`, `parallelism`, `timeout` |
| `qc.proof(*paths, rows=5, ...)` | `ssqc proof` | `rows` (1 to 100), and the arguments of `stats` but `hash` |

Both return a `MeasureResult`:

| Field | What it holds |
| --- | --- |
| `rows` | A dict per row: `qc.STATS_COLUMNS` (a row per column of each part: `row_count`, `non_null`, `nulls`, `min_value`, `max_value` and the rest) or `qc.PROOF_COLUMNS` (a row per value of each proof row: `row_number`, `column_name`, `value`). Numbers are numbers, a missing value is `None` |
| `columns` | The columns, in the program's order |
| `exit_code` | 0 when every part could be read, 1 when one could not (its rows say why, in `error`), 2 when a file could not be opened |
| `ok` | `exit_code == 0` |
| `summary` | The program's `measured:` line: the files, parts and rows |
| `errors`, `skipped` | As for `check` |
| `to_pandas()` | The rows as a pandas DataFrame |

The proof rows of a part are the first, the last and rows spread evenly
between them, and they are the same rows every time the file is read. See
[Stats and proof values](command-line.md#stats-and-proof-values) for what each
column holds.

## Rule packs and formats

| Function | Command | Returns |
| --- | --- | --- |
| `qc.rules_check(*paths, built_in=True, fetch=True)` | `ssqc rules check` | `RulesCheck`: `rows` (each with `subject`, `result`, `rules`, `message`) and `sound`, whether every pack parses and compiles and every dataset reads |
| `qc.rules_list(read_as="las", rules=..., packs=..., ...)` | `ssqc rules list --as` | A dict per rule a check of that format runs: `rule_id`, `pack`, `group`, `subgroup`, `status`, `severity`, `category`, `dimension`, `title` |
| `qc.formats()` | `ssqc formats` | A dict per format: `format`, `name`, `extensions` |
| `qc.version()` | `ssqc --version` | `ProgramVersion`: `version`, and `rule_library`, the commit of the built-in library the program carries |
| `qc.program()` | | The path of the program the package carries |

`rules_list` takes the selection arguments of `check`. Every function takes
`timeout`.

## In a pipeline

Each call runs the program as a process of its own, so calls are independent
and may run from several threads at once. A dataset's fetch program runs
with standard input closed, so a program that asks a question gets an end of
file instead of waiting. To hold a delivery to outcomes you know, compare
each file's verdict and its rules' outcomes with ones you keep, as the
estate's CI does
([deltaforge-org/subsurface-qc-estate](https://github.com/deltaforge-org/subsurface-qc-estate)).
