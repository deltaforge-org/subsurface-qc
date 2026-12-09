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
| `serve --config <file>` | Runs the QC service of a configuration until it is stopped; `--listen <address>` in place of the configuration's. See [The service](service.md) |
| `--version` | The program's version and the commit of the rule library it embeds |

## Options of `check`

| Option | What it does |
| --- | --- |
| `--rules <path>`, `-r` | A rule file, or a folder read for every `.yaml`, `.yml` and `.json` file below it (its hidden folders, such as `.git` and `.github`, left out); give it more than once for more. A `.json` dataset a pack declares is read as data, not as a rule file |
| `--packs <names>` | The packs to run: `all` (the default), or pack names with commas between them |
| `--as <format>` | Take only the files of this format. A file named on its own whose content carries no signature is read as it |
| `--group <names>` | Only the rules of these groups, with commas between them |
| `--subgroup <names>` | Only the rules of these subgroups (with `--group` too, a rule has to be in both) |
| `--test <ids>`, `--include` | Only these rules: ids, or the beginning of ids followed by `*`. A rule named exactly runs whatever its status |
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
| 0 | No rule failed at or above `--fail-on` |
| 1 | One did |
| 2 | The run could not be made: a path, an option, a rule pack or a dataset that is wrong, or a file that could not be checked |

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
