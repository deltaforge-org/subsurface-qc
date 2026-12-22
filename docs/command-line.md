# The command line

`ssqc` checks local files and folders, and runs as an HTTP service
that checks deliveries in Azure storage ([The service](service.md)). It is also
the language server of rule packs in an editor (`ssqc lsp`) and the MCP server
an AI assistant writes and reviews them with (`ssqc mcp`): see
[In an editor and an AI assistant](#in-an-editor-and-an-ai-assistant). It needs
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
ssqc check ./delivery --rules ./my-rules --output delivery.qc.json
ssqc check ./delivery --rules ./my-rules > report.txt
ssqc rules check ./my-rules
ssqc rules list --as las --rules ./my-rules
ssqc formats
ssqc metadata ./delivery --format csv > metadata.csv
ssqc serve --config service.yaml
ssqc lsp
ssqc mcp
ssqc --version
```

## Commands

| Command | What it does |
| --- | --- |
| (none) | At a terminal, opens the screen on the working folder to browse, search and check files ([The screen](#the-screen)); elsewhere, shows the help |
| `check <paths>` | Checks files, and the files of folders (the folders below them too, unless `--no-recurse`), against the built-in rule library and the packs of `--rules`. At a terminal, with no path, opens the screen to choose them |
| `rules check <paths>` | Checks rule files without any delivery: every file parses and holds well formed packs, and the packs compile beside the built-in library for every format they are for, the datasets their rules use read. `--no-built-in` checks a changed copy of the library itself. With no path, the rules the configuration names ([The configuration file](#the-configuration-file)) |
| `rules list` | Lists the rules a check of one format would run (`--as`, `las` by default), in the order it runs them, with the same rule options as `check`. It reads no master data |
| `master-data list <paths>` | Lists the master data the rules read: the day each register is from, when its source was last asked, and whether a check can judge by it. With no path, the rules the configuration names ([What is there, and how current](master-data.md#what-is-there-and-how-current)) |
| `master-data update <folders>` | For the rules repository's own scheduled job: runs the scripts its datasets name, and keeps what they bring with the day it is from (`--only <names>`, `--python <program>`). The only command that runs a script ([Keeping master data current](master-data.md#keeping-master-data-current)) |
| `secret set <name>` | Keeps a secret in this computer's credential store (Windows Credential Manager, the macOS keychain, the Linux kernel keyring) under `<name>`, for a configuration that reads it as `${keychain:<name>}`: typed, and not shown, at a terminal; else read whole from standard input (`ssqc secret set qc-rules-app-key < app.pem`). `secret delete <name>` takes it out. See [Secrets](#secrets) |
| `formats` | Lists the formats QC reads and the extensions a folder is listed for |
| `metadata <paths>` | Writes what each file holds, to confirm that it was imported correctly: with `--output`, [the metadata file](qc-file.md#the-metadata-file); else a list of its format and header values, each column's counts, least and greatest, and the values of one row. No rule runs. See [The metadata of a file](#the-metadata-of-a-file) |
| `serve` | Runs the QC service until it is stopped, its settings from its `SSQC_` environment variables and from a file `--config <file>` names; `--listen <address>` in place of theirs. See [The service](service.md) |
| `lsp` | Answers an editor as a language server on standard input and output: rule packs completed, explained on hover, outlined and checked as they are written. See [In an editor and an AI assistant](#in-an-editor-and-an-ai-assistant) |
| `mcp` | Answers an AI assistant as an MCP server on standard input and output: the QC reference and the tools to write and review rule packs, offline. See [In an editor and an AI assistant](#in-an-editor-and-an-ai-assistant) |
| `--version` | The program's version and the commit of the rule library it embeds |

## Options of `check`

| Option | What it does |
| --- | --- |
| `--rules <path>`, `-r` | A rule file, or a folder read for every `.yaml`, `.yml` and `.json` file below it (its hidden folders, such as `.git` and `.github`, left out); give it more than once for more. A `.json` dataset a pack declares is read as data, not as a rule file |
| `--packs <names>` | The packs to run: `all` (the default), or pack names with commas between them |
| `--as <format>` | Take only the files of this format. A file named on its own whose content carries no signature is read as it |
| `--group <names>` | The groups to run, with commas between them: `Standard`, `Extended`, or a group of your own packs. Naming no group and no subgroup runs the default set, every rule not written `enabled: false` (all but the Extended rules). `+name` adds a group to the default set and `-name` leaves one out: `--group +Extended` is the default set and every Extended rule, `--group=-Acme` the default set without your group `Acme`. A name alone runs only the groups named. The screen's `e` chooses the groups the same way ([Groups and the default set](rule-packs.md#groups-and-the-default-set)) |
| `--subgroup <names>` | The subgroups to run, beside the groups, written as `--group` writes groups: a name alone, `+name` or `-name`. `--group Standard --subgroup 'Well depths'` is the standard rules and that subgroup of Extended; `--subgroup '+Well depths'` is the default set and that subgroup. Where a rule's subgroup and its group are both named, its subgroup decides |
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
| `--no-hash` | Do not record each file's SHA-256 (`file_sha256`). By default every finding carries the SHA-256 of its file, which reads each file to its end: for a large delivery whose rules read only headers (most seismic), that is most of the run |
| `--plain` | Print the summary instead of opening the screen ([The screen](#the-screen)) |
| `--config <file>` | Read this configuration: the rules and options of every check ([The configuration file](#the-configuration-file)). `rules check` and `rules list` take it too |
| `--no-config` | Read no configuration, and write none: only the options of the command line |

Options every command takes:

| Option | What it does |
| --- | --- |
| `--format <table, json or csv>` | A report to read (the default), or every finding as a JSON array of objects or as CSV with a header row. A check's report on the console is the summary of its issues; `--output` gives the QC file, every test of every file |
| `--output <file>`, `-o` | Write to a JSON file instead of standard output: ssqc writes JSON files only ([Files ssqc writes and reads](#files-ssqc-writes-and-reads)), so `--output` gives JSON whatever `--format` is left at, and refuses `--format table` or `csv` with it. A check's file is the QC file: the summary first, then every test of every file with its proof ([The QC file](qc-file.md)); `metadata`'s is the metadata file ([The metadata file](qc-file.md#the-metadata-file)). With `--format json` named too, the file is the plain list `--format json` gives on standard output. For a report or CSV in a file, send standard output there: `ssqc check ./delivery > report.txt` |
| `--color <auto, always or never>` | Colour in the report: on a terminal unless `NO_COLOR` is set (the default), always, or never. A file written with `--output` never has colour |

## The configuration file

A configuration sets, once, the rules every check of a copy of `ssqc` runs and
the options its checks take. A business hands `ssqc` out with one, so a file
dropped on the program, or checked from the screen, is judged by the
business's own rules, kept in its own repositories, beside the built-in
library or in its place. The rules a business writes for itself are kept in
private repositories: `repositories` names them on GitHub, and the run brings
their rules with a personal access token or a GitHub App, with no git on the
computer. Its keys `repositories`, `rules`, `rules_update`, `built_in` and
`jobs` are those of [the service's configuration](service.md#configuration),
so a rules repository is named the same way on a desktop and in the service.

```yaml
# ssqc.yaml, beside ssqc.exe: the built-in library, the company's own rules
# (its master data checks among them) and a project's, read in this order.
repositories:
  - url: https://github.com/acme/qc-rules
    ref: main
    path: rules
    token: ${keyvault:acme-kv/qc-rules-token}
  - url: https://github.com/acme/project-qc-rules
    path: rules
    token: ${keyvault:acme-kv/project-qc-rules-token}
parameters:
  las.depth_tolerance: 0.01
reports: ${USERPROFILE}/Documents/QC reports
```

How the business's rules sit beside the library:

- **Beside it** (`built_in: true`, the default): the Standard rules run, and the
  business's own packs with them. A pack of its own takes a name of its own
  (`acme`, not `las`).
- **In place of part of it**: an override in a pack of the business's turns a
  rule, a subgroup or a whole group of the library off, and its own rules take
  their place: `overrides: [{ pack: las, group: Standard, enabled: false }]`
  leaves the library's LAS standard rules out and keeps everything else
  ([Overrides](rule-packs.md#overrides)).
- **In place of all of it** (`built_in: false`): only the business's rules run,
  such as its own copy of the library.
- **Only when chosen**: a pack, or a part of one, written `enabled: false` runs
  only when its group is chosen, as the library's Extended group does: with
  `e` on the screen, or `--group +<group>`. A project's or a partner's rules
  can be kept this way, in a repository of their own.

One configuration is read, the first of:

1. the file `--config` names;
2. the file the environment variable `SSQC_CONFIG` names;
3. `ssqc.yaml` in the program's own folder;
4. the machine's `ssqc.yaml`: `%ProgramData%\DeltaForge\Subsurface QC\ssqc.yaml`
   on Windows, `/etc/subsurface-qc/ssqc.yaml` on Linux and macOS;
5. your own `ssqc.yaml`: `%APPDATA%\DeltaForge\Subsurface QC\ssqc.yaml` on
   Windows, `~/.config/subsurface-qc/ssqc.yaml` on Linux and macOS (under
   `$XDG_CONFIG_HOME` when it is set).

`--no-config` reads none. The first two are read whether or not the file is
there, so a mistyped name is said rather than passed over. The business's
files come before your own, so a configuration a business hands out is never
hidden by a person's. At a terminal a check says which configuration it took
(`settings:`), and the screen names it beside the rules.

The first time you run `ssqc` yourself at a terminal and it finds no
configuration, it writes your own, every setting in it commented out with what
it does, and says where (`settings:`, and on the screen). As it is it changes
nothing: take the `#` off a setting to use it. It is written in your own
settings folder rather than beside the program, whose folder may be read-only
or shared by everyone who runs it. A program that runs `ssqc` (the Python and
Node.js packages, a pipeline) writes none, and neither does `--no-config`.
`ssqc serve` reads none of these files and writes none: the service takes
[its own configuration](service.md#configuration).

| Key | Default | What it is |
| --- | --- | --- |
| `rules` | none | Rule files or folders, read as `--rules` reads them and before the files of `--rules` |
| `repositories` | none | The business's rules repositories on GitHub or GitHub Enterprise Server, a list (or one alone, as a mapping), each brought before each run with no git on the computer: `url` (`https://github.com/<owner>/<repository>`), `ref` (a branch, tag or commit; the default branch when not given), `path` (the folder read; the whole repository when not given), and how it is read: `token` (where a personal access token is kept) or `app` (a GitHub App: `id`, `key`, where its private key is kept, and `installation`, looked up when not given); none for a public repository. `api_url` names an Enterprise Server's API when it is not `https://<host>/api/v3`. Each names its own `token` or `app`, so every repository may be read with a credential of its own. Their folders are read in the order given, before the files of `rules`; one named twice is refused. When GitHub cannot be reached, or refuses, the run reads the commit of each it brought last and says so (`rules:`); with none brought yet of one of them, it stops. See [Secrets](#secrets) |
| `rules_update` | none | A program run before the rules are read, to bring them up to date: `run` (the program and its arguments), `directory` (the configuration's folder by default), `env` (environment variables passed to it beside those every program needs) and `timeout` (30 seconds by default). When it fails the run says so (`rules:`) and reads the rules as they are. QC itself never runs git |
| `built_in` | `true` | `false` leaves the built-in library out, as `--no-built-in` does: the business's rules replace it, and `rules` or `repositories` must name some |
| `packs`, `groups`, `subgroups`, `tests`, `exclude`, `status` | none | The rules to run, as `--packs`, `--group`, `--subgroup`, `--test`, `--exclude` and `--status`: a name, or a list of names. A group added or left out is quoted in YAML: `groups: ["+Extended", "-Acme"]` |
| `min_severity` | none | As `--min-severity` |
| `parameters` | none | Rule parameters by their full names, as `--set` gives them: `{ las.depth_tolerance: 0.01 }` |
| `fail_on` | `error` | As `--fail-on` |
| `jobs` | one per processor | As `--jobs` |
| `hash` | `true` | `false` does what `--no-hash` does |
| `reports` | the working folder | The folder the screen's `s` writes the QC file in, and `m` the metadata, made when it is not there |
| `viewer` | `key` | The browser viewer of the results ([The browser viewer](#the-browser-viewer)): `key` (`w` on the screen opens it), `always` (each check's results open in the browser as it ends), or `off` (no viewer, and no `w`) |
| `viewer_style` | DeltaForge's look | A style sheet of the business's own for the browser viewer, read after DeltaForge's: its colours, fonts and logo ([Your own look](#your-own-look)) |

An option the command line gives wins over the configuration's, and `--set`
wins for the parameter it names; the rule files of both are read, the
configuration's first. A path may name an environment variable as `${NAME}`,
which must be set, and a relative path is read from the configuration's own
folder. A key the configuration does not know, or a value of the wrong kind,
stops the run with what is wrong. `ssqc rules check` with no path checks the
rules the configuration names, and `rules list` lists them, so a configuration
can be tried before it is handed out:

```sh
ssqc rules check --config ssqc.yaml
ssqc rules list --as las --config ssqc.yaml
```

The Python and Node.js packages run the program, so they read the same
configuration; their results' `rules` says when an update failed.

### Secrets

A token or a GitHub App's private key is never written in a configuration. A
configuration names where it is kept, and `ssqc` reads it when the run needs
it and holds it in memory only; a value written in its place is refused. The
same references serve the service ([Configuration](service.md#configuration)).

| Reference | Where the secret is kept |
| --- | --- |
| `${keyvault:<vault>/<name>}` | A secret of Azure Key Vault: `<vault>` is the vault's name (read at `https://<vault>.vault.azure.net`) or its https URL. It is read with your own Azure sign-in (`az login`, or `azd auth login`; on an Azure virtual machine `az login --identity` signs in as the machine's managed identity); the identity needs the Key Vault Secrets User role on the vault |
| `${keychain:<name>}` | This computer's credential store (Windows Credential Manager, the macOS keychain, the Linux kernel keyring), where `ssqc secret set <name>` puts it |
| `${file:<path>}` | A file, as a container platform mounts its secrets |
| `${env:<NAME>}` | An environment variable, for a pipeline whose platform sets it from a vault |

A fine-grained personal access token needs only **Contents: read** on the
rules repository. A GitHub App needs the same permission and an installation on
the repository's owner; `ssqc` asks it for a token that lasts an hour and reads
only that repository each time it brings the rules, so no token is stored.
Its private key is the `.pem` file GitHub gives, kept whole:

```sh
az keyvault secret set --vault-name acme-kv --name qc-rules-app-key --file app.pem
ssqc secret set qc-rules-app-key < app.pem     # or on this computer alone
```

```yaml
repositories:
  - url: https://github.com/acme/qc-rules
    path: rules
    app:
      id: 123456
      key: ${keyvault:acme-kv/qc-rules-app-key}
```

A run at a terminal says which commit it read (`settings: ... rules of
github.com/acme/qc-rules, folder rules at 1a2b3c4d5e6f`). The copies are kept in
your cache folder (`%LOCALAPPDATA%\DeltaForge\Subsurface QC\repositories` on
Windows, `~/.cache/subsurface-qc/repositories` on Linux,
`~/Library/Caches/subsurface-qc/repositories` on macOS).

## The metadata of a file

`metadata` answers a different question from `check`: not whether a file is right,
but what it holds, so you can confirm that it was imported correctly. No rule
runs.

```sh
ssqc metadata ./well_17.las --output well_17.las.metadata.json
```

writes [the metadata file](qc-file.md#the-metadata-file), one page of key numbers
in the terms of the file's format. For a log that is the well, how many curves and
rows, from which depth to which, and the curves that matter most, each with its
values, its least, greatest and mean, and three values at known depths to look up
where it went. It is the file the screen's `m` writes.

To see first whether a delivery is what was ordered, `--card` gives each file's
card: which well or survey it is, what it covers, and its curves:

```sh
ssqc metadata ./delivery --card
```

```text
well_17.las  ·  LAS 2.0  ·  well log
  well            17/4-2
  uwi             NO 17/4-2
  field           ALPHA
  company         ACME
  service company LOGCO
  log date        2026-11-30
  depth           1500 to 2850 M, step 0.1524 (DEPT)
  counts          12 curves · 8858 rows · 1 empty curves
  curves          DEPT M, GR GAPI, RHOB G/C3, NPHI V/V, DT US/F, ...
  empty curves    SP MV
```

A card is key information only: what the file says of itself and what it
covers, never a value of its data. With `--format json`, or `--output`, the
cards are a JSON array, as an AI assistant's `ssqc_metadata` gives them.

Without `--output`, or with `--format` named, the result is a list to load into a
table and compare by machine, one row for each header value and column:

```sh
ssqc metadata ./delivery
ssqc metadata ./delivery --parts --hash --format csv > metadata.csv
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

For this list the files are read as a table over them reads them, with the reader options of
`--option` alone (the metadata file counts a declared null as missing). A LAS file's declared null (such as -999.25) is a value unless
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
| `--card` | Each file's card in place of every value and column: which well or survey, what it covers, its curves (a table, or JSON) |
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

## The screen

At a terminal, `ssqc check` opens a screen in the DeltaForge look. Named
no file or folder (`ssqc` alone, or `ssqc check`), it opens on the working
folder to choose them:

- **The files**: the folder's folders, then its files, each with the format
  its name says QC reads it as (by content where two formats share the
  extension; the check tells the format by the content) and its size. `→` or
  `Enter` opens a folder and `←` goes up; `Space` marks a file or a folder;
  `Enter` on a file, or `c`, checks what is marked, or the line chosen when
  nothing is, with the rules the head of the screen names (the Standard rules
  and your own, or what the command line or `e` chose);
  `e` first chooses the groups of rules for it ([Choosing the
  groups](#choosing-the-groups)). `/` filters the folder as it is typed, and `Enter` then searches
  the folders below it by name. `←` at the top of a drive lists the
  computer's drives to open another (`d` lists them from anywhere, on
  Windows); a drive is opened, never checked whole. `g` goes to a path typed:
  `Tab` completes a folder's or file's name, a file's path opens its folder
  with the file chosen, `~` is the home folder, and a path that is not
  absolute is read from the folder shown.

While a check runs it shows how far it is and the file it checked last. When it is
done it shows only what is needed to decide: the run and the verdict of its
files at the top, and a list, a line per test or file, in tabs in the order a
delivery is looked through: its files, then what failed in them. It opens on
the issues, or on the files when there are none. A test's line opens with two
icons in place of words: how it came out (✓ passed, ✗ failed, ? not checked,
○ did not apply) and how much it matters (■ critical, ● error, ▲ warning,
· info), named on the list's lower edge, so a test that passed still shows
whether a failure of it would make a file invalid. A terminal that cannot draw
every symbol, such as the old Windows console, gets ones every console font
has (√ × in place of ✓ ✗); the screen looks the same on Linux, macOS and
Windows. Enter opens the line's card with everything else.

- **Files**: the files, the worst first, with their failures. A file's card
  lists each test that failed in it with its proof and fix, each that could
  not run and why, and the tests it passed, folded.
- **Issues**: each test that failed in a file or could not run on one, the
  worst first and then by what it checks, A to Z: its result, what it checks,
  and how many files it failed in.
  A test has a card for each file it ran on, titled with the file's name, the
  files it failed in first: the test (what it checks, its level, its id),
  how it came out in that file, and the proof, what was expected and what the
  file actually holds, and where. How to fix a failure and the standard the
  test comes from close it. ←→ steps to the test's next file, and past its
  last to the next test.
- **Passed** and **Did not apply**: the tests that held in every file they
  applied to, and those that applied to none.
- **Rules**: what is tested. Every rule of the built-in library for the
  formats of these files, and the rules of your own packs, each with how it
  came out in this run or why it did not run (an Extended rule, a status the
  run did not take, a rule the run's choice left out). A rule's card says what
  it checks, how to fix a failure, its reference and the parameters that
  change it, the rule as the public library writes it, and a link to its line
  in the library's repository. The program carries the library itself, so
  this reads without a network.

| Key | What it does |
| --- | --- |
| `↑` `↓`, `PgUp` `PgDn` | Choose a line |
| `Enter` | Open the line's card; in a card `↑` `↓` scroll, `←` `→` step to the line before or after, `a` shows what is folded (the passes, the rule as written), `Esc` closes it |
| `Tab`, `←` `→`, `1` to `5` | Show another tab |
| `r` | Show the rules, and back |
| `b` | Back to the files, to choose what to check next (a check of named paths opens them on the first path's folder) |
| `e` | Choose the groups of rules, and check the same files again with them ([Choosing the groups](#choosing-the-groups)); `Esc` comes back to the results where you were |
| `/` | Filter the list by a test's id, description or group, or a file's path; `Enter` keeps it, `Esc` clears it |
| `s` | Write the QC file, and stay: the screen says where it went. It is one JSON file, the summary first and then every test with its proof ([The QC file](qc-file.md)). Leaving with `q` then prints the summary to the console and names the file. It goes beside what was checked, named after it: `well_17.las` gives `well_17.las.qc.json`, a folder `delivery` gives `delivery.qc.json` beside it, and files picked in one folder are named after that folder. `reports` in the configuration names another folder for it. A file has one QC file: saving again writes over the one before |
| `m` | Write the metadata of the files checked as JSON ([The metadata file](qc-file.md#the-metadata-file)): the key numbers to check an import of each file by, in its format's own terms (for a log: the curves and rows, the depth range, and the main curves with their least, greatest, mean and three values at known depths), and the SHA-256 of the file when the check takes it. The screen shows the bar while the files are read, comes back to the results where you were, and says where it went. It is named and placed as the QC file is, `well_17.las` giving `well_17.las.metadata.json`, and saving again writes over it. Leaving with `q` names it |
| `w` | Open the results in your browser ([The browser viewer](#the-browser-viewer)), and stay. Not offered with `viewer: off` |
| `q`, `Esc` | Leave, with the run's counts on the console |

### Choosing the groups

`e` opens the choice of the groups of rules: in the files, for what is marked
or chosen; on the results, for the files checked. It offers only the groups
that have rules for the formats the files were told to be: a LAS file is
offered the groups with LAS rules, and a folder of logs and DLIS files one
line a group over both, a rule both formats share counted once.

- **The groups**: the library's `Standard` and `Extended`, then your own, from
  every repository the configuration names. Each line says how much of it
  runs: `[x]` all of it, `[ ]` none, `[~]` the part that runs by default (a
  group some of whose rules are written `enabled: false`, or that an override
  of yours turns on in part), how many of its rules run of how many, and
  whether it is the library's or yours.
- **Beside the group chosen**: where its rules come from, what runs of it now
  and by default, its rules for each format with that format's files, and its
  subgroups counted.

| Key | What it does |
| --- | --- |
| `↑` `↓`, `PgUp` `PgDn` | Choose a group |
| `Space` | Switch the group: all of it or none; a group that runs in part by default goes from that part, to all of it, to none |
| `1` to `9` | Switch the group of that number |
| `a`, `n`, `d` | All the groups, none, or as by default |
| `Enter` | Check with the groups chosen |
| `Esc` | Back, choosing nothing |

It opens on the rules the run takes, on the first group that does not run, so
`Space` then `Enter` checks with Extended too. The choice is the default set
changed group by group, as `--group "+Extended,-Acme"` writes it: every check
of the session takes it until it is chosen again, and the head of the screen
and of the files says it (`Standard rules + Extended`). A group the run named
that these files have no rules of stays as it was named, for the files checked
next. Rules of no group run whatever is chosen: give your packs a `group` to
choose them here. `e` says why it offers nothing where the run names its tests
(`--test`) or its subgroups alone (`--subgroup 'Well depths'`), which say
exactly what runs.

A file dropped on the screen's window is checked at once, over the files as
over the results of an earlier check; several dropped together are checked
together, and a folder is opened for you to choose from. While a path is typed
(`g`) it takes the place of what is typed. What is dropped while a check runs
is passed over. A path pasted is the same as a drop. Some terminals take no
drop; paste the path there.

A file dropped on the program (on Windows, onto `ssqc.exe` in Explorer) is
checked as `ssqc check <file>` is: `ssqc <path>` with a path that exists is a
check of it. At a terminal its results open on the screen.

`q` or `Esc` while the check runs stops it, with exit status 130. Leaving
from the files after a check gives that check's counts and exit status; the
files a check skipped are said on standard error once the screen is closed. The screen
takes its colours from `DF_THEME` (`dark`, the default, `light` or
`high-contrast`), as the DeltaForge command line does, and draws none with
`--color never` or `NO_COLOR`.

The screen opens only for a person: not with `--output`, `--format json` or
`csv`, or `--plain`, and not when standard input or output is not a terminal
(a script, a pipeline, CI, the Python and npm packages). Those print as the
rest of this page says.

## The browser viewer

`w` on the results opens them in your browser: the same files, tests, cards
and proof as the screen, in the DeltaForge look or the business's own, with
the QC file and the metadata to download. The page follows each
check made while ssqc runs.

Results open in the terminal at first. The page's **Open results in**
switch, Browser or Terminal, says where they open from now on: with Browser,
each check's results open in the browser as it ends, this time and the next
times ssqc runs; with Terminal, they stay in the terminal and `w` opens them
in the browser. ssqc keeps the choice in your own `preferences.json`, beside
your own `ssqc.yaml` (a JSON file of one setting), and it wins over the
configuration's `viewer: key` or `always`, never over `off`. `viewer: always`
in a configuration sets the browser for everyone who runs with it.

It is built to be safe on a work computer:

- It listens on `127.0.0.1` only, on a port the system picks, and only while
  the screen is open. Nothing listens before `w`, and nothing after ssqc ends.
- The browser never names a file. The page shows the check you ran in the
  terminal, and its downloads are made from that check, so a page cannot have
  ssqc read or write anything on disk.
- The link ssqc opens works once: it is swapped for a session that only that
  browser holds, and every other request needs it.
- A request must name ssqc's own address and come from ssqc's own page, so
  another website cannot reach it through the browser, even by pointing a
  name of its own at `127.0.0.1`.
- The page loads its scripts, styles, pictures and fonts from ssqc alone, and
  shows every text as text.

Where no browser can be opened (over SSH, say), the screen shows the link to
open once.

### Your own look

A business gives the viewer its own colours, fonts and logo with a style sheet
shipped beside its configuration:

```yaml
viewer_style: brand/viewer.css
```

It is read after DeltaForge's own, so whatever it sets wins. Four base colours
are enough, as every surface, line and tint of the page is mixed from them,
the way the DeltaForge GUI mixes its own:

```css
:root {
  --ground: #0B1A2A;      /* the page */
  --ink: #EEF3F8;         /* the text */
  --accent: #3A9BE8;      /* links, focus, the chosen line */
  --ok: #5CC08A;          /* what passed */
  --failed: #F0604D;      /* what failed */
  --logo: url("logo.svg");
  --brand-name: "Acme Data QC";
}
```

Give a light ground a dark ink, and set `:root[data-scheme="light"]` and
`:root[data-scheme="dark"]` for a look of each; any other rule of the page may
be overridden too. Pictures and fonts the style sheet names with `url()` are
read from its folder: style sheets, SVG, PNG, JPEG, GIF, WebP and icons, and
WOFF, WOFF2, TTF and OTF fonts, nothing else. A complete example is
[examples/desktop/brand](../examples/desktop/brand/viewer.css).

## Files ssqc writes and reads

ssqc holds the files it touches to a few types, so a configuration, a rule
pack or a page cannot have it write or read anything else:

| | Types | What |
| --- | --- | --- |
| Written | `.json` | The QC file and the metadata: the screen's `s` and `m`, and `--output`. A report or CSV goes to standard output, which you may send to a file yourself (`> report.txt`) |
| Written | `ssqc.yaml` | Your own configuration, once, when you have none ([The configuration file](#the-configuration-file)) |
| Written | `preferences.json` | Where results open, as the browser page's switch sets it, beside your own `ssqc.yaml` |
| Written | the registers of a rules repository, and `.master-data.json` | By `ssqc master-data update` alone, in the repository's own job ([Keeping master data current](master-data.md#keeping-master-data-current)) |
| Read | `.yaml`, `.yml`, `.json` | A configuration, and rule packs ([Rule packs](rule-packs.md)) |
| Read | `.csv`, `.tsv`, `.tab`, `.txt`, `.json`, `.ndjson`, `.jsonl` | Master data a rule pack declares, whatever its `format` says ([Master data](master-data.md)) |
| Read | style sheets, pictures, fonts | The viewer's style folder ([Your own look](#your-own-look)) |
| Read | the formats QC reads | The files checked, each told by its content: a file of any other type is passed over once its first bytes say so, and nothing of it is kept |

The browser page sets one thing, where results open, and ssqc keeps it in
`preferences.json`; its downloads are your browser's. The rules
of a private repository ([The configuration file](#the-configuration-file))
are brought into a folder of their own as the repository holds them, its
master data with them, and nothing of it is written outside that folder. A
script among them is never run: checks run no script.

They are brought before the first check, and before a later one when they were
last asked for more than five minutes ago, so a screen left open all day judges
by the rules and the master data of now. GitHub is asked whether there is
something new, and only that is downloaded; the screen says so while it is
(`Getting the latest rules and master data`), and Esc goes on with those that
are here.

`--no-fetch`, and `fetch` in a configuration, are of release 1.8 and before,
when a check could run the scripts itself. They are still taken, and do nothing.

## The report

A check without the screen shows the summary of its issues on the console
([The summary](#the-summary)). The report is the detail, written to standard
output with `--format table` when it is not a terminal, so it goes to a file
like this:

```sh
ssqc check ./delivery --rules ./my-rules --format table > report.txt
```

It lists the files worst first, each with its verdict and
a table of every rule it was checked against: the outcome, the rule's level, the
rule and what it checks, and how many things failed of those checked. What
failed comes first, the most severe first, and what passed last. Under the table
each failure is spelled out: the problem, what was expected and what was
actually found, and how to fix it. Every failure shows both, so a result can
be checked by hand: the actual is each place the rule failed with the value
found there (and how many more places there are), or the value found where no
place says it. The rules that could not run are named once for each reason. A
summary closes the report. A line on standard error shows how far the run is
while it checks, and once it is done names each dataset it read, with the
file's SHA-256.

`--format json` and `csv` carry every finding kept, one row each, with the columns of the [findings table](how-qc-works.md#findings). Every finding says the run it is of
(`run_id`, `checked_at`, `tool`), the rules it was judged by (`rule_library`,
`rules_sha256`) and the bytes of its file (`file_sha256`), so findings kept in a
database stay traceable; the report and the summary name the run under their
heading.

## The summary

The summary is what a check prints on the console (with `s` on the screen, or
without the screen): one line per test, what passed and what did not, across
every file the run checked. The detail of each file is the report
([The report](#the-report)), or the QC file `--output` writes
([The QC file](qc-file.md)), which opens with the same summary.

```text
Result        Description                                  Test                   Count
Error         The index curve declares its unit            las.curve.index_unit   failed in 3 of 36 files
Warning       The well section names the province, county  las.well.region        failed in 34 of 36 files
Not checked   The log holds data                           las.data.rows          not checked in 1 of 36 files
Passed        The file declares its LAS version            las.version.declared   passed in 36 of 36 files
```

- **Result**: where the test failed in a file, the level of the failure
  (`Critical`, `Error`, `Warning` or `Info`); `Not checked` where it could not
  run, as on a file that cannot be read; else `Passed`. The worst come first,
  and the tests of one result are listed by their description, A to Z, so the
  same tests are in the same order in every run.
- **Description**: what the test checks.
- **Test**: the rule's id, to look it up, change it or turn it off.
- **Count**: how many files came out so, of the files the test applied to.

The tests that applied to no file are counted on one line, and the counts of
the run close the summary: the delivery's verdict and the files that keep it
out, the files by verdict, and the tests by result. A run of more than one group
of rules also counts each group's tests apart, so the Standard rules (what the
format's standard requires) stand beside the Extended ones (which inform):

```text
Delivery           with errors · 3 of 36 files to fix
Files         36   0 invalid · 3 with errors · 31 with warnings · 2 valid
Tests         70   58 passed · 0 critical · 1 error · 11 warning · 0 info · 0 not checked
Standard      48   47 passed · 0 critical · 1 error · 0 warning · 0 info · 0 not checked
Extended      22   11 passed · 0 critical · 0 error · 11 warning · 0 info · 0 not checked
```

The delivery is as good as its worst file: one file with errors is a delivery
with errors. A failure on a row of a log names the depth beside the row's
number (`GR row 1834 at DEPT 1512.5 M: 400`), and a run of rows the depths it
spans, so it is found in the log as a person reads it.

A check with neither `--output` nor `--format json` or `csv` that does not open
the screen writes the summary to standard output, fitted to the terminal, or
with every line whole through a pipe. With them, the summary closes the run on a terminal, after the findings;
when standard error is not a terminal (a script, a pipeline, the Python and
npm packages) it keeps its one line of counts instead. With `--outcomes`
leaving some outcomes out, the summary says those findings are not counted.

## Exit status

| Status | When |
| --- | --- |
| 0 | No rule failed at or above `--fail-on` (for `metadata`: every header and part could be read) |
| 1 | One did (for `metadata`: a header or a part could not be read; its row says why) |
| 2 | The run could not be made: a path, an option, a rule pack or a dataset that is wrong, or a file that could not be checked or opened |
| 130 | A check stopped on the screen before it ended |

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

## In an editor and an AI assistant

`ssqc lsp` and `ssqc mcp` answer on standard input and output: the editor or
the assistant starts them, and they end when it does. Neither needs an account
or a network. `lsp` reads the rule pack the editor sends it. `mcp` reads the
built-in library and this reference, which are inside the program, and opens
files only for `ssqc_check` and `ssqc_metadata`: the paths the assistant was
given, read as `ssqc check` and `ssqc metadata` read them, and never changed.

In VS Code, the DeltaForge Subsurface QC extension
([delta-forge.subsurface-qc](https://marketplace.visualstudio.com/items?itemName=delta-forge.subsurface-qc))
carries `ssqc` and runs both: rule packs are checked as you type, and GitHub
Copilot and Claude Code get the QC tools with nothing to set up. Where it
carries no `ssqc` for the platform it runs the one on the PATH; its setting
`subsurfaceQc.ssqcPath` names another.

Elsewhere:

| Where | How |
| --- | --- |
| Claude Code | `claude mcp add --scope user subsurface-qc -- ssqc mcp` |
| Claude Desktop, Cursor | Under `mcpServers` in its configuration: `"subsurface-qc": { "command": "ssqc", "args": ["mcp"] }` |
| Codex | In `~/.codex/config.toml`: `[mcp_servers.subsurface-qc]` with `command = "ssqc"` and `args = ["mcp"]` |
| Another editor | Its language client starts `ssqc lsp` for YAML files. A file that is not a rule pack is answered with nothing |

The tools `ssqc mcp` gives an assistant:

| Tool | What it answers |
| --- | --- |
| `list_ssqc_docs` | This reference by category, or the pages a search finds |
| `get_ssqc_doc` | One page of this reference, whole, by its id |
| `ssqc_check_kinds` | Every check kind by group, or one with every argument it takes |
| `ssqc_rule_library` | The built-in rules, their YAML, parameters, groups and subgroups, and the curve mnemonics |
| `ssqc_validate_rules` | The engine's review of a pack or a whole suite from its text, as `ssqc rules check` makes it |
| `subsurface_columns` | What a column or curve of a format means in its published standard, with its unit |
| `ssqc_check` | The check of files or a folder you name (at most 200 files), as `ssqc check` makes it. First a summary: the delivery's verdict, the files to fix, the tests by group (Standard beside Extended), the files to look at and each test that failed with in how many files. Then, asked for, every test once with the files it failed in, what it found and how to fix it (`view: by_rule`), or the findings themselves, a page at a time (`view: findings`) |
| `ssqc_metadata` | What files you name hold. First each file's card: its well or survey, its identifier, field and company, the depth it covers and at what step, and every curve with its unit. Asked for (`view: columns`), every header value and each column's type, unit, counts and range, as `ssqc metadata` measures them |

So an assistant answers "can I accept this delivery", "is this the well I
ordered" or "why did this file fail" from the files themselves, the summary
first, and tries a suite on sample files before it hands it over. A failure on a
row of a log names its depth beside the row's number, so it is found in the log
as a person reads it. The tools give key information only: verdicts, counts,
what a test found and where, and what a file says of itself, never the data a
file holds. For a whole delivery it gives you the `ssqc check` command.

The MCP server of the DeltaForge platform offers the same tools, from the same
code, beside its own.
