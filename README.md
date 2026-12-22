# DeltaForge Subsurface QC

**Know which files to accept and which to send back before you load your data.**

Check well logs, seismic files and models against industry standards and your own acceptance rules. DeltaForge Subsurface QC gives you a verdict for each file, shows where a check failed and gives you a list of corrections to share with the supplier. The original files stay untouched.

[Check files locally for free](https://deltaforge.org/subsurface-qc#install) · [AI-assisted QC in VS Code](https://marketplace.visualstudio.com/items?itemName=delta-forge.subsurface-qc) · [Run QC in Azure](https://marketplace.microsoft.com/en-us/product/businessiq.subsurface-qc) · [Load accepted data into Delta Lake](https://deltaforge.org/subsurface#load)

![How Subsurface QC works: rules written in VS Code with AI and kept in one git repository check a file dropped on the desktop tool and a storage container through the QC service, and both give the same findings with proof](docs/images/qc-workflow.svg)

## Check your first delivery

[Install the free tool](https://deltaforge.org/subsurface-qc#install) and point it at a folder. You don’t need a DeltaForge account. It is free under the [Elastic License 2.0](#licence).

```sh
ssqc check ./delivery
```

For files already in Azure, [run QC from Azure Marketplace](https://marketplace.microsoft.com/en-us/product/businessiq.subsurface-qc) in your own subscription. There is no software charge. Azure resource charges apply.

## AI-assisted QC in VS Code

The free [DeltaForge Subsurface QC extension for VS Code](https://marketplace.visualstudio.com/items?itemName=delta-forge.subsurface-qc) brings AI assistance to your QC. Describe what your business requires of a delivery, and GitHub Copilot or Claude Code builds the rules with you:

- **From your requirements to a checked rule suite:** the assistant gets the QC tools. It starts from the built-in library, writes the rule files with your master data beside them, has the QC engine check every one before handing them over, and tells you how to run them.
- **Ask about a file:** "which curves does this log have", "why did this file fail". The assistant reads the file you name and checks it, and answers from what it holds. Your files are read, never changed.
- **Suggestions for every part of a rule:** the keys, the check kinds and their arguments, the column selectors, the functions of an expression, and the built-in library's rules, parameters, groups and subgroups.
- **Explanations on hover:** what a check kind takes, what a library rule checks and how to change it, what a parameter is set to and which rules read it.
- **Mistakes marked as you write them:** a key a rule does not take, a misspelt check kind, a version a format does not have, or a library rule that does not exist, each with the name you most likely meant.

The extension carries the `ssqc` program, so there is nothing else to install and no account to make. Then run the rules with `ssqc check ./delivery --rules ./my-rules`, or in Azure. In another editor or assistant, the same program serves them: `ssqc lsp` and `ssqc mcp` ([In an editor and an AI assistant](docs/command-line.md#in-an-editor-and-an-ai-assistant)). The [DeltaForge extension](https://marketplace.visualstudio.com/items?itemName=delta-forge.delta-forge) includes all of it, beside the platform.

## After sign-off

Use the [DeltaForge platform](https://deltaforge.org/subsurface#load) to load supported files into Delta Lake in one command. Schedule subsequent deliveries and [connect your reporting tools](https://deltaforge.org/adbc) to the resulting tables. The QC tool runs independently and never loads your files into Delta Lake on its own.

## Check against your own records

Compare header values with your well register, curve dictionary or survey
register. Keep a CSV, TSV or JSON file beside your rules. This example
matches the well ID and checks the elevation against the register.

```yaml
lookups:
  well: { dataset: wells, find_by: [UWI = $header.well.UWI] }
rules:
  - id: acme.well.elevation
    title: The kelly bushing is where the well master says
    severity: warning
    category: business
    dimension: accuracy
    check:
      kind: assert
      that: 'abs(metres($header.parameter.EKB, $unit.parameter.EKB) - $lookup.well.KB_M) <= 0.1'
```

The registers are kept in your rules repository, so everyone who checks has
them with the rules and has nothing to run first. A scheduled job of the
repository keeps them up to date, and every result says the day they are from.
See [Keeping master data current](docs/master-data.md#keeping-master-data-current).

This repository holds the documentation, the rule library DeltaForge
Subsurface QC ships with, example packs, and under Releases the
`ssqc` command line for Linux, Windows and macOS. The source code is not
public.

## What is here

| Path | What it is |
| --- | --- |
| [`docs/`](docs/README.md) | The reference: how QC works, rule packs, every check kind and argument, the expression language, master data, the command line, the QC file, the service |
| [`schemas/osdu/`](schemas/osdu/QualityAssurance.1.0.0.json) | The OSDU schema of the QC file: the assurance that a file was validated before it was loaded ([The QC file in OSDU](docs/qc-file.md#the-qc-file-in-osdu)) |
| [`llms.txt`](llms.txt) | The reference indexed for an assistant that writes rule packs |
| [`LICENSE`](LICENSE) | The Elastic License 2.0, under which Subsurface QC, its packages and this repository's rule library are free ([Licence](#licence)) |
| `rules/<pack>/` | The rule library DeltaForge Subsurface QC ships with: a folder for each pack (`core` for every file, and one for each format), and in it a file for each subgroup |
| `examples/rules/example.yaml` | An example of a business's own pack; every name and value in it is made up |
| `examples/formats/` | One small file of each of the 23 formats QC reads, written for the DeltaForge demos; none is third-party data |
| `examples/expected/` | What `examples/formats/` comes to with the rule library of the release |
| `examples/service/` | The configuration and container image of the QC service, reading deliveries in Azure storage |
| `examples/github/` | The scheduled job that keeps the master data of your rules repository up to date |
| Releases | `subsurface-qc-<version>-linux-x64.tar.gz`, `subsurface-qc-<version>-windows-x64.zip` (and `.msi`), and in a release built for macOS `subsurface-qc-<version>-macos-arm64.tar.gz` and `-macos-x64.tar.gz`, each with a GPG signature, and `SHA256SUMS-subsurface-qc` |
| PyPI `deltaforge-subsurface-qc` | The Python package: the program of the release and [a Python API](docs/python.md) |
| npm `deltaforge-subsurface-qc` | The Node.js package: the `ssqc` command and [a Node.js API](docs/node.md), with the program of the release downloaded at install |
| `ghcr.io/deltaforge-org/subsurface-qc` | The container image of each release, the service by default, signed with cosign |

## Install

| Package | For | Install |
| --- | --- | --- |
| [![PyPI](https://img.shields.io/pypi/v/deltaforge-subsurface-qc?label=PyPI)](https://pypi.org/project/deltaforge-subsurface-qc/) | Python on Linux, Windows and macOS | `pip install deltaforge-subsurface-qc` |
| [![npm](https://img.shields.io/npm/v/deltaforge-subsurface-qc?label=npm)](https://www.npmjs.com/package/deltaforge-subsurface-qc) | Node.js on Linux, Windows and macOS | `npm install deltaforge-subsurface-qc`, or `npx deltaforge-subsurface-qc check ./delivery` |
| [![winget](https://img.shields.io/winget/v/DeltaForge.SubsurfaceQC?label=winget)](https://github.com/microsoft/winget-pkgs/tree/master/manifests/d/DeltaForge/SubsurfaceQC) | Windows | `winget install DeltaForge.SubsurfaceQC` |
| [![Chocolatey](https://img.shields.io/chocolatey/v/deltaforge-subsurface-qc?label=Chocolatey)](https://community.chocolatey.org/packages/deltaforge-subsurface-qc) | Windows | `choco install deltaforge-subsurface-qc` |
| [![Scoop](https://img.shields.io/scoop/v/deltaforge-subsurface-qc?bucket=https%3A%2F%2Fgithub.com%2Fdeltaforge-org%2Fscoop-bucket&label=Scoop)](https://github.com/deltaforge-org/scoop-bucket/blob/main/bucket/deltaforge-subsurface-qc.json) | Windows | `scoop bucket add deltaforge https://github.com/deltaforge-org/scoop-bucket`, then `scoop install deltaforge-subsurface-qc` |
| [Homebrew tap](https://github.com/deltaforge-org/homebrew-tap/blob/main/Formula/deltaforge-subsurface-qc.rb) | Linux and macOS | `brew install deltaforge-org/tap/deltaforge-subsurface-qc` |
| [Container image](https://github.com/orgs/deltaforge-org/packages/container/package/subsurface-qc) | Docker, Kubernetes, Azure Container Apps | `docker pull ghcr.io/deltaforge-org/subsurface-qc:<version>` |
| [![Release](https://img.shields.io/github/v/release/deltaforge-org/subsurface-qc?label=release)](https://github.com/deltaforge-org/subsurface-qc/releases/latest) | Any machine | the archive for your system, below |

### What every package is checked against

Every package installs the same program, built once per release from one
commit, and no package rebuilds it:

- **Signed at the build.** The Windows program is signed with Authenticode,
  the macOS one with a Developer ID and notarized by Apple. Every archive has
  a GPG signature, and `SHA256SUMS-subsurface-qc` lists their checksums,
  signed as well.
- **Pinned by checksum.** winget, Chocolatey, Scoop and Homebrew each name the
  release archive and its SHA-256, and refuse a download that does not match.
  The npm package checks the archive it downloads against
  `SHA256SUMS-subsurface-qc` and installs nothing that does not match.
- **Tested before upload.** The Python wheels are built from the release
  archives only after each matches its checksum. The Linux wheel is installed
  in a clean environment and must come to the outcomes published in
  [`examples/expected/`](examples/expected) before any wheel is uploaded.
- **Proved and signed.** The container image is built from the Linux archive
  after its checksum matches, run once to prove it is the version, and signed
  with cosign, with provenance and an SBOM.
- **Reviewed by the channels.** winget manifests pass Microsoft's validation
  and a moderator, and Chocolatey packages its community moderation.

From Python, the package also gives `check`, findings as dicts or a pandas
DataFrame, and rule pack checks ([docs/python.md](docs/python.md)):

```python
import deltaforge_subsurface_qc as qc

result = qc.check("./delivery", rules="./my-rules")
frame = result.to_pandas()
```

From Node.js, the npm package gives the same `check`, `metadata` and rule pack
checks, with TypeScript types ([docs/node.md](docs/node.md)):

```js
const qc = require("deltaforge-subsurface-qc");

const result = await qc.check("./delivery", { rules: "./my-rules" });
for (const [path, verdict] of result.files) console.log(verdict, path);
```

## Download and run

Or download the archive for your system from Releases and unpack it. The
Windows program is signed with Authenticode, the macOS one with a Developer ID
and notarized. To check a download against the published checksums:

```sh
sha256sum --check --ignore-missing SHA256SUMS-subsurface-qc
```

Try it on the examples first, from the root of this repository: a file of each
format QC reads ([`examples/`](examples/README.md)):

```sh
ssqc check examples/formats --status all
```

A whole estate, a made-up operator's rules, registers and deliveries kept in a
fork of this repository, is
[deltaforge-org/subsurface-qc-estate](https://github.com/deltaforge-org/subsurface-qc-estate):
the way to keep yours.

Then check a delivery against the built-in packs and your own:

```sh
ssqc check ./delivery --rules ./my-rules
ssqc check ./delivery --rules ./my-rules --output delivery.qc.json
```

Each file is checked as the format its content is, by the same signature
table DISCOVER reads, so a renamed file is checked as what it is and
`core.file.extension` reports its name. A file whose content carries no
signature is taken by its extension, unless that extension is one an ordinary
format shares (`.xml`, `.json`, `.ndjson`, `.txt`, `.dat`).

At a terminal `ssqc` alone opens a screen in the DeltaForge look on the
working folder: browse the folders and drives, search for files or type a
path, mark them, and check them, Enter with the Standard rules and your own,
and `e` to choose the groups first, Extended among them, from those with rules for the formats found in the files. A file dropped on the window, or on the program, is
checked at once. A
check opens the screen too: the verdict of
the files and a list of the tests with an issue, the files, and the rules,
each line only what is needed to decide. Enter opens a line's card with the
proof (what was expected, what was observed, where) and how to fix it; on the
Rules tab, what each rule checks and the rule as the library writes it. `s`
saves the [QC file](docs/qc-file.md), one JSON file with the summary first and
then every test with its proof, named after the file checked
(`well_17.las.qc.json`), and stays; `m` saves the metadata of the
files checked the same way (`well_17.las.metadata.json`: one page of key numbers to check
an import by, in each format's own terms), and stays; `w` opens the results in your
browser, whose Open results in switch (Browser or Terminal) says where results open from now on; `q` leaves,
with the summary on the console when something was saved.

The browser viewer shows the same files, tests, cards and proof, in the
DeltaForge look or a business's own: a style sheet shipped beside the
configuration (`viewer_style`) sets its colours, fonts and logo. It listens on
127.0.0.1 only while the screen is open, opens with a link that works once,
answers only its own page, and the browser never names a file: it shows the
check you ran in the terminal, and downloads its QC file and metadata.

Scripts, CI, pipes and `--plain` print the summary instead: one line per test,
with its result and how many files it failed or passed in. ssqc writes JSON
files only: `--output` gives the QC file, and the report to read goes to standard output, which you may send to a file:

```sh
ssqc check ./delivery --rules ./my-rules --output delivery.qc.json
ssqc check ./delivery --rules ./my-rules --format table > report.txt
```

The report lists the files worst first, each with its verdict
(`invalid`, `errors`, `warnings` or `valid`) and a table of every rule it was
checked against: the outcome, the rule's level, the rule and what it checks,
and how many things failed of those checked. What failed comes first, the
most severe first, and what passed last; rules of one standing are listed by
what they check, A to Z, so every run lists them in the same order. Under the table each failure is
spelled out (what was found, where, and how to fix it), and the rules that
could not run are named once for each reason. A summary closes the report.
`--outcomes fail` lists only the rules that failed. A line on standard error
shows how far the run is while it checks. Colour follows the terminal, `NO_COLOR` and `--color`; a
report sent to a file never has colour.

A run names the groups and subgroups of the library it runs. With none
named it runs the default set, the Standard rules (and your own); `+name` adds a group or subgroup to it and `-name` leaves one out; naming any alone
runs exactly those, or one test:

```sh
ssqc check ./delivery
ssqc check ./delivery --group Standard --subgroup "Well depths,Units of measure"
ssqc check ./delivery --group Standard,Extended
ssqc check ./delivery --group +Extended
ssqc check ./delivery --subgroup "~Version section"
ssqc check ./delivery --test las.structure.version
```

| Command | What it does |
| --- | --- |
| `ssqc` | At a terminal, opens the screen on the working folder to browse, search and check files |
| `ssqc check <paths>` | Checks files, and the files of folders (the folders below them too, unless `--no-recurse`) |
| `ssqc rules check <paths>` | Checks rule packs without any data: every pack parses and compiles for every format it is for |
| `ssqc rules list --as <format>` | Lists the rules a check of one format runs |
| `ssqc formats` | Lists the formats QC reads and the extensions that name them |
| `ssqc metadata <paths>` | Writes the key numbers to check an import of each file by, in its format's own terms: for a log how many curves and rows, the depth range, and the main curves with three values at known depths; for seismic the traces and samples; for a model the cells, porosity and permeability ([The metadata file](docs/qc-file.md#the-metadata-file)) |

`check` takes these options:

| Option | What it does |
| --- | --- |
| `--rules <path>` | A rule file, or a folder read for every `.yaml`, `.yml` and `.json` file below it (its hidden folders, such as `.git` and `.github`, left out); give it more than once for more |
| `--packs <names>` | The packs to run: `all` (the default), or pack names with commas between them |
| `--as <format>` | Take only the files of this format. Without it, each file is of the format its content is (the signature table DISCOVER reads), or of the one its extension claims when the content carries no signature |
| `--group <names>` | The groups to run, with commas between them: `Standard`, `Extended`, or a group of your own packs. Naming no group and no subgroup runs the default set: every rule but the Extended ones. `+name` adds a group to the default set and `-name` leaves one out (`--group +Extended`, `--group=-Acme`); a name alone runs only the groups named |
| `--subgroup <names>` | The subgroups to run, beside the groups, written as `--group` writes groups (a name alone, `+name`, `-name`): a rule runs when its subgroup, or else its group, is named to run |
| `--test <ids>` | Only these tests: rule ids, or the beginning of ids followed by `*`, which run whether or not they are in the default set; a test named exactly runs whatever its status (`--include` is the same option) |
| `--exclude <ids>` | Not these rules |
| `--status <statuses>` | The rule statuses to run: `active` (the default), `inactive`, `development`, or `all` |
| `--no-built-in` | Leave the built-in library out, so the run is only the packs of `--rules` (`rules check` and `rules list` take it too) |
| `--min-severity` | Only the rules of this severity or above: `info`, `warning`, `error` or `critical` |
| `--set <name=value>` | Set a rule parameter for this run, by its full name, as `--set las.depth_tolerance=0.01`; give it more than once for more |
| `--outcomes` | Only the findings of these outcomes |
| `--examples <n>` | How many places a failing rule lists, from 0 to 1000 (5 by default) |
| `--fail-on <severity>` | Exit with status 1 when a rule of this severity or above fails: `info`, `warning`, `error` (the default), `critical` or `never` |
| `--plain` | Print the summary instead of opening the screen |
| `--config <file>` | Read this configuration: the rules and options of every check |
| `--no-config` | Read no configuration, only the options of the command line |
| `--format <table, json or csv>` | A report to read (the default), or every finding as JSON or CSV. On the console the report is the summary of the issues |
| `--output <file>` | Write the [QC file](docs/qc-file.md) instead of standard output: the summary, then every test with its proof. With `--format json` named too, every finding as a plain list (ssqc writes JSON files only) |
| `--color <auto, always or never>` | Colour in the report: on a terminal (the default, unless `NO_COLOR` is set), always, or never |

A business hands `ssqc` out with a configuration, `ssqc.yaml` beside the
program (or the file `SSQC_CONFIG` names, or the machine's), that names its own
rules repositories (a list: the company's rules, a project's, a partner's) beside the built-in library or in its place, and sets the
options of every check. They may be private on GitHub: `ssqc` brings
their rules, and the master data beside them, before a run with a personal access token or a GitHub App, whose
secret is kept in Azure Key Vault or the computer's credential store and never
written in the file, with no git on the computer. A
file dropped on the program is then judged by the business's rules. Where
there is none, the first run at a terminal writes your own `ssqc.yaml`, every
setting commented out, for you to change. See
[the configuration file](docs/command-line.md#the-configuration-file).

The exit status is 0 when no rule failed at or above `--fail-on`, 1 when one
did, and 2 when the run could not be made (a path, an option or a rule pack
that is wrong). In a rules repository's CI, `ssqc rules check .`
refuses a pack that is wrong before it reaches a delivery.

## As a service

The same program runs as an HTTP service, so a pipeline can check a delivery
where it lands, in Azure storage, without copying it anywhere:

```sh
ssqc serve --config service.yaml      # or its settings as SSQC_ environment variables
```

```sh
curl -sS -X POST https://subsurface-qc.internal.example/v1/folder \
  -H "Authorization: Bearer $QC_TOKEN" -H "Content-Type: application/json" \
  -d '{"location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/"}'
```

A pipeline asks one of two questions before it loads anything. `POST /v1/folder`:
what can I process in this folder? The answer lists the files that are ready,
and those kept back with why. `POST /v1/file`: can I process this file? The
answer is yes or no, with every test and its proof. A file that did not change
is not checked again, so a folder of thousands of files is answered in about
the time it takes to list it, and each file's [QC file](docs/qc-file.md) is kept
for the pipeline to store with what it loads, in OSDU too.

The service reads only the storage its configuration names, with the identity
it runs as (a managed identity on Azure Container Apps), and serves rules it
has validated; a reload that finds them wrong keeps the last good rules.

A first question about a large folder is answered with 202 and the address to
ask again, which any replica answers. Every finding of a delivery in one answer
is `POST /v1/check`, or `POST /v1/checks` to be asked for later. So the service
runs as many replicas behind a load balancer, scaled on its load, each
refreshing its rules and master data on a schedule. See [The service](docs/service.md).

On Azure, [deploy/azure](deploy/azure/README.md) deploys it in one step, as a
Bicep template or the same deployment in Terraform: the service on Container
Apps with a managed identity, a storage account for the deliveries and the
asynchronous checks that takes no key, Log Analytics and autoscaling. The
published image runs as it is, with the built-in rule library; an image built
FROM it carries your packs.

## The rule library

The rules under `rules/` are the ones every `ssqc` release runs when
no pack is named: each release embeds the library as it stood when the release
was built, and `ssqc --version` names the commit it was taken from.
The library is two groups, each in subgroups a run names:

| Group | Holds | Runs |
| --- | --- | --- |
| `Standard` | The rules of each format's published standard, in subgroups that follow the standard's own sections, and the rules every file is held to | By default |
| `Extended` | Rules of our own, inspired by the data-quality rules of industry standards such as PPDM, in subgroups by subject: `Well identity`, `Well location`, `Well depths`, `Well elevations and datums`, `Well dates and status`, `Directional surveys`, `Logs and curves`, `Log runs and passes`, `Units of measure`, `Coordinates and coordinate systems`, `Cores and samples`, `Formation tops and zones`, `Sample and fluid analysis`, `Well tests and pressures`, `Drilling and completion`, `Dates and times`, `Seismic acquisition`, `Seismic data` and `Bin grids`. They inform rather than judge: each fails as a warning | When a run names them, or your pack turns them on |

A pack is a folder, and each file in it holds the rules of one subgroup, so
`rules/las/4-data.yaml` is the `~A section` subgroup of the `Standard` group
and `rules/las/extended/well-depths.yaml` the `Well depths` subgroup of the
`Extended` group. The number in front of a file's name only keeps the files
in the order a run reports them. A business that wants some of the Extended
subgroups in every run turns them on in its own pack:

```yaml
overrides:
  - { group: Extended, subgroup: 'Well depths', enabled: true }
```

Every format QC reads has a pack, and every pack has active rules. A rule
whose basis has not yet been confirmed against its standard, or that only
some deliveries require, is in development or inactive: a run leaves it out
unless it asks for `--status development` (or `all`).

| Pack | For | Its Standard subgroups | What its Standard rules hold |
| --- | --- | --- | --- |
| `core` | every format | File, Naming, Structure, Data | The file is not empty (critical), has the extension of the format its content is, has a portable name, has no namesake in the delivery, reads as its format (critical) and holds data |
| `las` | LAS 1.2, 2.0 and 3.0 | ~Version section, ~Well section, ~Curve section, ~Parameter section, ~A section, File | The version and well sections the Log ASCII Standard requires, a ground level below the kelly bushing, the drill floor and any other depth reference on the rig, a unique well identifier, unique curve names, an index curve with its unit, index values that are complete, in order and at the declared step, start and stop values that match the data, a reading for every curve on every line, readings apart from each other, missing readings written as the declared NULL, a region (2.0) and a valid delimiter (3.0), the departures from the standard the reader read past, no duplicate files, and a last line that ends |
| `segy` | SEG-Y | Binary header, Textual header | The declared revision, sample interval, samples per trace and measurement system, and a textual header written as card images |
| `dlis` | DLIS (API RP66 V1 and V2) | Storage unit label, ORIGIN set, Frames, File | The declared version, an ORIGIN set, the well, field and company named (in the ORIGIN in V1, in the DLIS-CONTEXT object in V2), frames that read to their end, and no duplicate files |
| `segd` | SEG-D rev 1 to 3 | General header, Channel sets, Traces | A published revision, the date and time of the first scan, the general header blocks revision 3 requires, at least one scan type, a defined base scan interval, demultiplexed format codes in rev 3, numbered channel sets with their sampling interval, traces that read and are told apart |
| `ukooa` | UKOOA P1/90, SEG-P1, IOGP P1/11 | Header, Positions | The header records, with the client (H0300) and the geophysical contractor (H0400), a line name and point number on every position, latitudes and longitudes within range, a day of the year and a valid time of day |
| `bingrid` | IOGP P6/11 | Format, Positions | The declared format version, bin grid and map coordinates on every position, a header that says which is which, defined perimeter segment methods, and no position given twice |
| `p2nav` | IOGP P2/11 | Format | The declared format version, and records that read to their end |
| `lis` | LIS-79 | Frames | Frames that read to their end, a depth that runs one way, and curves that declare their units |
| `witsml` | WITSML 1.3.1.1, 1.4.1.1, 2.0 and 2.1 | Logs | A published version, log data that reads, and curve mnemonics without the characters WITSML forbids |
| `resqml` | RESQML 2.0.1 and 2.2 | Objects | A published version, canonical and unique uuids, and a citation title, originator and creation time on every object |
| `zmap` | ZMAP+ | Header, Nodes | More than one row and column, a valid field width, nodes starting in column 1, an X and a Y extent the right way round, and a node block that reads |
| `irap` | Irap binary and ASCII | Surface | A Y increment that is not negative, and nodes that read |
| `rmswell` | RMS well | Well | Format version 1.0, a well head that names and places the well, and samples that read |
| `zgy` | ZGY | Traces | Bricks that decode, and one trace for each inline and crossline |
| `sgz` | SGZ | Traces | Compressed blocks that decode |
| `vds` | VDS | Traces | Chunks that decode, every trace read to its end |
| `ags4` | AGS4 | File, Groups, Names and types, References | A published edition, ASCII text, the PROJ, TRAN, UNIT and TYPE groups (one PROJ and one TRAN row) in an AGS4 edition, group and heading names of the AGS4 form, AGS4 data types, every unit, data type and pick-list value listed in its group, and the record link delimiter and concatenator |
| `grdecl` | ECLIPSE GRDECL | Cells | Cells that read, no keyword that changes arrays after the file writes them, porosity, net-to-gross, permeability and active cell values within range, and (inactive, for a delivery that requires it) the corner-point geometry in every file |
| `roff` | ROFF binary and ASCII | Cells, Tags | The version tag, cells that read, porosity, net-to-gross and permeability within range, a file type RMS writes, and corner splits of 1, 2, 4 or 8 |
| `eclipse` | ECLIPSE binary output | Grid, Summary specification, Initial properties | Arrays that read, the keywords an EGRID and an SMSPEC are built from, MAPUNITS and GRIDUNIT of METRES, FEET or CM, and INIT porosity, net-to-gross and permeability within range |
| `eclipsedeck` | ECLIPSE input deck | Sections | Records that read, the RUNSPEC, GRID, PROPS, SOLUTION and SCHEDULE sections of a .DATA deck, keywords of up to eight characters, and the unit system given in RUNSPEC |
| `shapefile` | ESRI Shapefile | Features | Shapes and attribute records that read, and no record left marked deleted |
| `geotiff` | GeoTIFF and BigTIFF | Images, Cloud optimised, Georeferencing | Strips or tiles all present, a positive pixel scale, EPSG codes in range, a GeoKeyDirectory and a tie to model space, and (inactive, for a delivery that requires cloud optimised files) tiled images with square tiles |

The Standard group holds only what follows from a published standard or from
the file's own declarations, and the Extended group what a well, a log or a
survey makes likely (a depth within the well's total depth, a unit of the
right kind, a position within its grid). Naming conventions, curve lists and
the ranges a business expects belong to a business, in a pack of its own. That pack can also change the
severity of a built-in rule, or turn it off, with `overrides`, and do the same
to a whole group or subgroup of the library at once.

The library grows through pull requests to this repository. A new rule comes
in with `status: development`, so a run leaves it out unless it asks for
`--status development` or names the rule with `--test`; it becomes `active`
once it has been run against real deliveries and reports what it should.

A copy of the library has the built-in packs' names, so it is checked and run
in place of the built-in library, not beside it. Before opening a pull
request, check the changed library, then run it over a delivery:

```bash
ssqc rules check rules --no-built-in
ssqc check ./delivery --rules rules --no-built-in --status all
```

The first reads every pack the way a release will and refuses one that is
wrong; the second shows what the changed rules find.

## Rule packs

The full reference is in [`docs/`](docs/README.md): [rule packs](docs/rule-packs.md),
[check kinds](docs/check-kinds.md), [expressions](docs/expressions.md) and
[master data](docs/master-data.md). What follows is an overview.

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
values a check can refer to), `parameters`, `datasets` and `lookups` (master
data, see [docs/master-data.md](docs/master-data.md)), its `rules` and its `overrides`. An
override names a `rule` of any pack and gives it a new `severity`, or
`enabled: false`; or a `group`, a `subgroup` or both (with `pack` to keep it to
one pack's rules) and does the same to every rule in it, as
`{ group: Extended, enabled: false }`; or it names a `parameter` of any pack and
gives it a `value`. A rule's own override wins over its subgroup's, which wins
over its group's ([docs/rule-packs.md](docs/rule-packs.md#overrides)).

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
| `when` | Optional: a condition written as an expression (`when: '$lookup.well.OFFSHORE = "Y"'`), or one on a header field, on a named part of the file name, or on whether the file holds a part (`when: { part: GRIDHEAD }`, with `negate: true` for a file that does not) |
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
| Master data and expressions | `lookup_found`, `assert` |

Every kind and every argument it takes is in [docs/check-kinds.md](docs/check-kinds.md).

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
`less_or_equal`, `greater` or `greater_or_equal`. Two header fields in
different units of length (a ground level in `M`, a kelly bushing in `F`) are
compared in metres, and so is the tolerance; two in different units that are
not both lengths are not compared.

`header_field_range` with a `unit` states its `min` and `max` in that unit
of length (`m`, `cm`, `mm`, `km`, `ft`, `ftus`, `in`, `0.1 in`), and each
field is converted from the unit it declares, so one limit holds a file in
feet and a file in metres alike. A field in no unit of length is not judged.
A `field` that names only a `section` holds every field of it to the range:

```yaml
check:
  kind: header_field_range
  field: { section: well }
  max: 15240
  unit: m
  null_field: { section: well, name: NULL }
```

`null_field` names the field that holds the file's null, here the LAS
`NULL`: in `header_field_range` and `header_fields_compare`, as in
`header_field_present`, a value equal to it is no value.

`header_field_date` with `earliest` or `latest` (a day written `YYYY-MM-DD`,
or `today`) holds the date between them. `today` is the day of the run, with
a day allowed either side for a file dated in another time zone. A value
that is not a date in `formats` is then left to a rule without them, so a
file is not told twice that its date is not one.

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

## Licence

DeltaForge Subsurface QC is free under the [Elastic License 2.0](LICENSE):
use it in production at any company, copy it and pass it on. The licence does
not allow offering it to others as a hosted or managed service; for that,
[ask us about a commercial licence](https://deltaforge.org/pages/contact.html).
The rule library in `rules/` is under the same licence. Rule packs you write
are yours. Checking your own files stays free, and each release keeps the
licence it ships with.
