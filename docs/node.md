# Node.js

The `deltaforge-subsurface-qc` npm package runs QC from Node.js. Installing it
downloads the signed `ssqc` program of the same release for your platform, and
the functions run that program and read what it writes. A check from Node.js
therefore gives the same findings as [the command line](command-line.md),
[Python](python.md) and [the service](service.md).

```sh
npm install deltaforge-subsurface-qc               # the Node.js API and the ssqc command
npx deltaforge-subsurface-qc check ./delivery      # run it once, without installing
```

| Platform | Program |
| --- | --- |
| Linux x64 | glibc 2.35 or later: Ubuntu 22.04, Debian 12, RHEL 10 and later |
| Windows x64 | Windows 10 and later; Windows on Arm through its x64 emulation |
| macOS | Apple silicon and Intel |

Node.js 18 or later. The package needs nothing else.

## How the program is installed

The package carries no program. Its install script downloads the release
archive for your platform from
[the releases](https://github.com/deltaforge-org/subsurface-qc/releases) and
checks it against the release's `SHA256SUMS-subsurface-qc` before unpacking
it. An archive that does not match is not installed. The program goes into
the package's `vendor/` folder.

- **Install scripts turned off** (`npm install --ignore-scripts`): the `ssqc`
  command and the API download the program the first time they need it.
- **Behind a proxy:** the download uses npm's `https-proxy` or `proxy`
  setting, or `HTTPS_PROXY`, except for the hosts `NO_PROXY` lists. A proxy
  that asks for credentials takes them in its URL
  (`http://user:password@proxy:8080`).
- **No access to GitHub:** download the archive for your platform from the
  releases page and put `ssqc` (`ssqc.exe` on Windows) in
  `node_modules/deltaforge-subsurface-qc/vendor/`.

## The `ssqc` command

The package's `ssqc` command runs the program with the arguments given and
ends with its exit status. After `npm install -g deltaforge-subsurface-qc` it
is on the PATH; in a project that depends on the package, `npx ssqc` runs it;
without installing anything, `npx deltaforge-subsurface-qc` takes the same
arguments.

```sh
npx deltaforge-subsurface-qc check ./delivery --rules ./my-rules --output delivery.qc.json
```

Ctrl-C reaches the program from the terminal. On Linux and macOS, `SIGTERM`
and `SIGHUP` sent to the command are passed to the program, so
`ssqc serve` drains its checks before it stops.

## `check`

```js
const qc = require("deltaforge-subsurface-qc");   // or: import qc from "deltaforge-subsurface-qc"

const result = await qc.check("./delivery", { rules: "./my-rules" });

for (const [path, verdict] of result.files) console.log(verdict, path);   // worst first
for (const finding of result.failures) {
  console.log(finding.file_path, finding.rule_id, finding.message);
}
```

```text
qc.check(paths, { rules, packs, groups, subgroups, tests, exclude, status,
                  minSeverity, builtIn, parameters, readAs, outcomes, examples,
                  recurse, failOn, jobs, parallelism, timeout, signal })
  -> Promise<CheckResult>
```

Checks files, and the files of folders, against the rule packs. `paths` is
one path or an array of them; a path is a string or a `file:` URL. Each
option is an option of `ssqc check`:

| Option | Command option | What it does |
| --- | --- | --- |
| `rules` | `--rules` | A rule file or folder, or an array of them, run beside the built-in library |
| `packs` | `--packs` | The packs to run: `all` (the default) or pack names |
| `groups`, `subgroups` | `--group`, `--subgroup` | The groups and subgroups to run, together; none runs the default set, the Standard rules and your own. `+name` adds one to the default set and `-name` leaves one out (`"+Extended"`); a name alone runs only what is named |
| `tests`, `exclude` | `--test`, `--exclude` | Only these rule ids, or not these; an id may end in `*` |
| `status` | `--status` | `active` (the default), `inactive`, `development`, or `all` |
| `minSeverity` | `--min-severity` | Only the rules of this severity or above |
| `builtIn: false` | `--no-built-in` | Leave the built-in library out |
| `parameters` | `--set` | Rule parameters by their full names: `{ "las.depth_tolerance": 0.01 }`; a value may be a number, text, a boolean or an array |
| `readAs` | `--as` | Take only the files of this format |
| `outcomes` | `--outcomes` | Only the findings of these outcomes, as `["fail"]` |
| `examples` | `--examples` | How many places a failing rule lists |
| `recurse: false` | `--no-recurse` | Do not check the folders below the paths |
| `failOn` | `--fail-on` | The severity at which `exitCode` is 1 |
| `jobs`, `parallelism` | `--jobs`, `--parallelism` | How many files are checked at once, and how many blocks of one large file are read at once (a number, or `auto`) |
| `timeout` | | Milliseconds the check may take; past it, the program is stopped and the promise rejects with a `QcError` |
| `signal` | | An `AbortSignal`; when it aborts, the program is stopped and the promise rejects with the signal's reason |

A list of names is given as an array or as one text with commas between the
names. A name in an array may not hold a comma. An option the function does
not take, or a value of the wrong type, throws a `TypeError`.

### `CheckResult`

| Field | What it holds |
| --- | --- |
| `findings` | An array of objects, one per rule per file, with the keys of `qc.COLUMNS` in that order ([the findings table](how-qc-works.md)) |
| `exitCode` | 0 when no rule failed at or above `failOn`, 1 when one did, 2 when a file could not be checked |
| `ok` | `exitCode === 0` |
| `files` | A `Map` of each file checked to its verdict (`invalid`, `errors`, `warnings` or `valid`), worst first |
| `failures` | The findings whose outcome is `fail` |
| `summary` | The line of counts: files, verdicts, findings and outcomes |
| `errors` | The files that could not be checked, and why |
| `skipped` | The files of the paths that were not checked, and why |
| `datasets` | The master data the findings were judged against: each dataset's rows, columns, file and SHA-256 |
| `rules` | What became of the rules a configuration names ([The configuration file](command-line.md#the-configuration-file)) when it is worth saying: an update that failed, so the check read them as they were |

A run that cannot be made at all (a path that is not there, an option, or a
rule pack that is wrong) rejects with a `qc.QcError` carrying the program's
own message, the one `ssqc` prints. A file that could not be checked does not
reject: it is in `errors`, and `exitCode` is 2.

## `metadata`

What each file holds, to confirm that it was parsed correctly and that a copy
of it, such as a table in a lake, is complete: its format, version and size,
the values of its header, what each column holds, and the values of one row.
No rule runs.

```js
const metadata = await qc.metadata("./delivery", { options: { blank_undefined: true } });
for (const row of metadata.rows) {
  if (row.source === "header") {
    console.log(row.file_path, row.section, row.name, row.value, row.unit);
  } else {
    console.log(row.file_path, row.name, row.row_count, row.non_null,
      row.min_value, row.max_value, row.row_number, row.value);
  }
}
```

| Function | Command | Options |
| --- | --- | --- |
| `qc.metadata(paths, {...})` | `ssqc metadata` | `readAs`, `parts` (every part each file holds), `hash` (each file's SHA-256), `options` (reader options, the ones the files were converted with), `recurse`, `jobs`, `parallelism`, `timeout`, `signal` |

It returns a `MetadataResult`:

| Field | What it holds |
| --- | --- |
| `rows` | An object per row, with the columns of `qc.METADATA_COLUMNS`: one per value of a header (`source` is `header`) and one per column of a part (`source` is `data`). Numbers are numbers, a missing value is `null` |
| `columns` | The columns, in the program's order |
| `exitCode` | 0 when every header and part could be read, 1 when one could not (its row says why, in `error`), 2 when a file could not be opened |
| `ok` | `exitCode === 0` |
| `summary` | The program's `measured:` line: the files, header values, parts and rows |
| `errors`, `skipped` | As for `check` |

See [The metadata of a file](command-line.md#the-metadata-of-a-file) for what
each column holds and how to check a parse or a copy by it.

## `metadataFile`

The metadata file of each file, the one `ssqc metadata --output` and the
screen's `m` write: the key numbers to check an import of the file by, in one
structure for every format ([The metadata file](qc-file.md#the-metadata-file)).
A log's curves each with their count and sum, a seismic file's traces, a
model's porosity, each with values at known places. No rule runs.

```js
const written = await qc.metadataFile("./delivery");
for (const document of written.documents) {
  for (const curve of document.curves || []) {            // a log's every curve
    console.log(document.file.name, curve.name, curve.values, curve.sum);
  }
  for (const item of document.items || []) {              // the key items of any format
    console.log(document.file.name, item.type, item.name, item.min, item.max);
  }
}
```

| Function | Command | Options |
| --- | --- | --- |
| `qc.metadataFile(paths, {...})` | `ssqc metadata --output` | `readAs`, `hash`, `options`, `recurse`, `jobs`, `parallelism`, `timeout`, `signal`, as for `metadata` |

It returns a `MetadataFileResult`:

| Field | What it holds |
| --- | --- |
| `documents` | An object per file: its metadata file (`format`, `file`, `kind`, `about`, `counts`, `ranges`, `parts`, `items`, `curves`, `errors`; a section with nothing to say is left out) |
| `exitCode` | 0 when every file could be read, 1 when a part of one could not (its document's `errors` says why), 2 when a file could not be opened |
| `ok` | `exitCode === 0` |
| `summary`, `errors` | As for `metadata` |

## Rule packs and formats

| Function | Command | Resolves to |
| --- | --- | --- |
| `qc.rulesCheck(paths, { builtIn })` | `ssqc rules check` | `rows` (each with `subject`, `result`, `rules`, `message`) and `sound`, whether every pack parses and compiles and every dataset reads |
| `qc.rulesList("las", { rules, packs, ... })` | `ssqc rules list --as` | An object per rule a check of that format runs: `rule_id`, `pack`, `group`, `subgroup`, `status`, `severity`, `category`, `dimension`, `title` |
| `qc.formats()` | `ssqc formats` | An object per format: `format`, `name`, `extensions` |
| `qc.version()` | `ssqc --version` | `version`, and `ruleLibrary`, the commit of the built-in library the program carries |
| `qc.program()` | | The path of the program, downloaded first if it is not there |

`rulesList` takes the selection options of `check`. Every function takes
`timeout` and `signal`. The package carries TypeScript types (`index.d.ts`).

## In a pipeline

Each call runs the program as a process of its own, so calls are independent
and may run at once. A dataset's fetch program runs with standard input
closed, so a program that asks a question gets an end of file instead of
waiting. To hold a delivery to outcomes you know, compare each file's verdict
and its rules' outcomes with ones you keep, as the estate's CI does
([deltaforge-org/subsurface-qc-estate](https://github.com/deltaforge-org/subsurface-qc-estate)).
