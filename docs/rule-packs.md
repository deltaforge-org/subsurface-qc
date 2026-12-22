# Rule packs

A rule pack is what a business writes to say what a good file is. It is YAML
1.2 (JSON is read the same way), kept in a repository of rules, so every change
to a rule is reviewed, kept in its history and can be rolled back. The built-in
library is written in exactly this form.

Write packs in VS Code with the free [DeltaForge Subsurface QC
extension](https://marketplace.visualstudio.com/items?itemName=delta-forge.subsurface-qc):
everything on this page is offered, explained and checked as you type, the
built-in library's rules, parameters, groups and versions among it, and GitHub
Copilot and Claude Code get the QC tools to write and validate a whole suite
([Writing a pack in VS Code](README.md#writing-a-pack-in-vs-code)).

```yaml
pack: acme
version: '3'
title: Acme delivery rules
description: What Acme accepts from its logging contractors.
formats: [las]
vocabularies:
  approved_curves: [DEPT, GR, RHOB, NPHI]
parameters:
  max_gamma: { default: 300, description: 'The highest gamma ray we accept, in GAPI' }
datasets:
  wells: { file: masters/wells.csv, key: UWI }
lookups:
  well: { dataset: wells, find_by: UWI = $header.well.UWI }
rules:
  - id: acme.curves.known
    title: Every curve is one we accept
    severity: warning
    category: data
    dimension: conformity
    check: { kind: columns_allowed, vocabulary: approved_curves }
  - id: acme.gamma
    title: Gamma ray within what we accept
    severity: warning
    category: data
    dimension: accuracy
    check: { kind: value_range, columns: [GR], min: 0, max: '${max_gamma}' }
  - id: acme.well.known
    title: The well is in the well master
    severity: error
    category: business
    dimension: consistency
    check: { kind: lookup_found, lookup: well }
overrides:
  - { rule: core.file.name_characters, severity: error }
  - { parameter: las.depth_tolerance, value: 0.01 }
```

## The pack

| Key | Type | Required | Means |
| --- | --- | --- | --- |
| `pack` | text | yes | The pack's name: letters, digits, `_` and `-`. Every rule id of the pack begins with it and a dot. A run names packs by it (`--packs acme`) |
| `version` | text | no | The pack's own version, for the record |
| `title` | text | no | What the pack is, in a line |
| `description` | text | no | What it is for |
| `formats` | list | no | The formats its rules are for; every format when there are none. A rule's own `formats` are some of these. Names (a name a reader is also known by, as `sgy` or `p190`, is the same format): `las`, `segy`, `dlis`, `segd`, `ukooa`, `bingrid`, `p2nav`, `lis`, `witsml`, `resqml`, `zmap`, `irap`, `rmswell`, `zgy`, `sgz`, `vds`, `ags4`, `grdecl`, `roff`, `eclipse`, `eclipsedeck`, `shapefile`, `geotiff` |
| `group`, `subgroup`, `status`, `enabled` | text, boolean | no | Defaults for the rules of this file that do not give their own ([Groups and the default set](#groups-and-the-default-set)) |
| `vocabularies` | mapping | no | Named lists of values its checks name with `vocabulary` |
| `parameters` | mapping | no | Values its rules read by name, each with a default |
| `datasets` | mapping | no | Master data its rules check files against ([Master data](master-data.md#datasets)) |
| `lookups` | mapping | no | How a file finds its row of a dataset ([Master data](master-data.md#lookups)) |
| `rules` | list | no | Its rules |
| `overrides` | list | no | Changes it makes to the rules, the groups and subgroups of rules, and the parameters of any pack ([Overrides](#overrides)) |

A key the pack does not have is an error, naming the pack and the key.

### A pack in several files

A pack can be spread over several files, each with the same `pack` name, so a
library keeps `rules/las/1-version.yaml` and `rules/las/4-data.yaml` as one
pack `las`. A file's `group`, `subgroup`, `status` and `enabled` are the
defaults of its own rules, so a file says once which group it is. The files of one pack may repeat
its title, description, version and formats but not contradict them.
`formats` is the pack's, not a file's: a pack for LAS logs and WITSML
trajectories says `formats: [las, witsml]` in every file that gives it (a
file may leave it out), and each rule keeps to its own with `formats: [las]`
or `formats: [witsml]`. Two files of one pack that give different formats are
refused. A
vocabulary, a parameter, a dataset or a lookup may be declared in one file, or
the same in several. A rule id given twice is an error. Folder layout itself
carries no meaning.

### Names across packs

Rule ids, pack names, dataset names and lookup names are each one space across
every pack of a run. A pack of a business may not take a built-in pack's name: a
changed copy of the built-in library runs with `--no-built-in`, in its place.
Two packs that declare a dataset or a lookup of one name differently are
refused; a pack's rules may read another pack's dataset, lookup, vocabulary or
parameter.

## Rules

| Field | Type | Required | Means |
| --- | --- | --- | --- |
| `id` | text | yes | Unique, beginning with the pack's name and a dot: `acme.well.known` |
| `title` | text | yes | What the rule asks, as a statement |
| `severity` | `info`, `warning`, `error`, `critical` | yes | How much a failure matters. A critical rule that fails makes the file invalid |
| `category` | `file`, `naming`, `structure`, `header`, `data`, `business` | yes | Which part of a file it looks at |
| `dimension` | `completeness`, `validity`, `consistency`, `conformity`, `uniqueness`, `accuracy`, `integrity` | yes | What it measures |
| `check` | mapping | yes | What it checks: a `kind` and its arguments ([Check kinds](check-kinds.md)) |
| `description` | text | no | More of what it checks and why |
| `group`, `subgroup` | text | no | Where it sits in a library, which a run names to run it; no comma in them |
| `status` | `active`, `inactive`, `development` | no | `active` (the default) runs; `inactive` is kept but not run, its id never reused; `development` runs only when a run asks for it |
| `enabled` | boolean | no | `false`: the rule runs only when chosen, by a run that names its group, its subgroup or its id, or by an override that turns it on. `true` when not given |
| `reference` | text | no | The standard, section or document it comes from, carried into each finding |
| `remediation` | text | no | What to do when it fails, said to whoever fixes the file, carried into each finding |
| `formats` | list | no | The formats it is for, within its pack's |
| `versions` | list | no | The versions of a format's standard it is for (`['3.0']`), as [Versions](#versions) lists them; a file of another version is `not_applicable` |
| `when` | condition | no | A condition the file must meet for the rule to apply at all |

### `when`

A rule applies to a file only when its `when` holds; otherwise it is
`not_applicable`, saying why. It is written in one of two ways.

As an expression ([Expressions](expressions.md)), the most flexible:

```yaml
when: '$lookup.well.OFFSHORE = "Y" and not empty($header.parameter.EKB)'
```

An expression may ask whether the part the rule reads holds a column, by its
name or a selector of any number of columns, which is known before any of
its rows is read: the rule below applies to a log only when it has a
resistivity curve.

```yaml
when: 'hasColumn(`$quantity:resistivity`)'
```

Or as a mapping on exactly one of a header field, a named part of the file's
name, or a part of the file:

| Key | Means |
| --- | --- |
| `header` | A header field ([field](check-kinds.md#header-fields-field-fields-left-right-null_field-step_field)) whose value decides |
| `file_name` | A named group of a pattern over the file's name: `{ pattern: '_(?P<kind>[A-Z]+)\.las$', capture: kind }` |
| `part` | A part the file holds: the rule applies when the file holds it |
| `in`, `vocabulary`, `dataset` | The values that make the rule apply (not with `part`) |
| `negate` | `true` applies the rule when the value is not one of them, or the file does not hold the part |

```yaml
when: { file_name: { pattern: '_(?P<kind>[A-Z]+)\.las$', capture: kind }, in: [PLT, ILT] }
when: { part: GRIDHEAD, negate: true }
when: { header: { section: well, name: CTRY }, in: [NO], negate: true }
```

### Rules on a part of a file

A rule on the data of a file reads the part its format reads by default, or the
one its check's `part` names ([part](check-kinds.md#the-part-part)). These rules
read the wells, the well datums and the trajectory stations of WITSML
documents ([WITSML objects](how-qc-works.md#witsml-objects)); each is
`not_applicable` to a document that holds no such part.

```yaml
pack: acme
formats: [witsml]
rules:
  - id: acme.well.status
    title: Every well states its status
    severity: error
    category: data
    dimension: completeness
    check: { kind: null_fraction, columns: [statusWell], max: 0, part: { object: well } }
  - id: acme.datum.kelly_bushing
    title: A kelly bushing is at most 150 ft above its datum
    severity: warning
    category: data
    dimension: accuracy
    check:
      kind: row_assert
      that: "convert(elevation, unitOf(elevation), 'ft') <= 150"
      where: "code = 'KB'"
      part: { object: well/wellDatum }
  - id: acme.station.deeper
    title: Each station is deeper along the hole than the one before
    severity: error
    category: data
    dimension: consistency
    check: { kind: monotonic, column: md, direction: increasing, part: { object: trajectory/trajectoryStation } }
```

### The columns a rule names

A rule names a part's columns as the format's reader names them. A name the
part does not have makes the rule `not_applicable` to the file, saying which,
so the names are worth getting right:

- `ssqc metadata <file> --parts` lists every part of a file and every column
  of each, with its type, its unit and its value in one row: the names to
  write. A business runs it on one file of each kind it receives. It lists a
  part as a table reads it, and a LAS log's table repeats the well header and
  parameters on each row (`well_uwi`, `well_strt`); QC reads a log's curves
  alone, and `--option include_well_header=false --option
  include_parameters=false` lists the columns as a rule reads them.
- The columns a format's table always has (a P1/90 position's `record_type`,
  `line_name`, `point_number`, `latitude`, `longitude`, `easting`, `northing`,
  `water_depth`, `day_of_year`, `time_of_day`; a SEG-Y trace's header fields)
  are listed with what each means in its standard by the MCP server's
  `subsurface_columns` tool.
- A log's curves (LAS, DLIS, LIS) are the file's own: a rule names a curve as
  files write it, or by what it is with `$mnemonic:` and `$quantity:`
  ([selectors](check-kinds.md#columns-columns-column-left-right)), which pick
  the spellings of QC's mnemonic vocabulary: the MCP server's
  `ssqc_rule_library` tool lists them with `show: mnemonics`. A curve a file
  names otherwise is named as the file writes it.
- A WITSML object's columns are its elements, named by a rule
  ([WITSML objects](how-qc-works.md#witsml-objects)): a 1.4.1 trajectory
  station has `md`, `tvd`, `incl`, `azi`, `dls`, `disp_ns`, `disp_ew`, each
  with its `uom` as `md_attr_uom`, and its trajectory's `trajectory_attr_uid`
  and `trajectory_name_well`.

### Versions

A rule's `versions` and a `version_in` check name versions as each format's
files declare them (`$file.version`), compared ignoring case and as numbers
where they are numbers (`'2'` is `'2.0'`). A version a format does not have is
refused when the rules are read, naming the versions there are:

| Format | Versions |
| --- | --- |
| `las` | `1.2`, `2.0`, `3.0` |
| `segy` | `0`, `1.0`, `2.0`, `2.1`, and `su` for a Seismic Unix file |
| `dlis` | `V1`, `V2` (RP66 version 1 and 2) |
| `segd` | `1.0`, `2.0`, `2.1`, `3.0`, `3.1` |
| `ukooa` | `p190`, `p184`, `segp1`, `p111` (UKOOA P1/90, P1/84, SEG-P1, IOGP P1/11) |
| `resqml` | `2.0`, `2.0.1`, `2.2` |
| `ags4` | `3` (an AGS3 file), `4` (one that names no edition), `4.0`, `4.0.1`, `4.0.2`, `4.0.3`, `4.0.4`, `4.1`, `4.1.1`, `4.2` |
| `geotiff` | `classic`, `bigtiff` |
| `witsml` | the version its root declares: 2 to 4 whole numbers with a dot between them, such as `1.4.1.1` or `2.1` |
| `bingrid`, `p2nav` | the version its format identification record states: two whole numbers, such as `1.1` |
| `roff` | two whole numbers, such as `2.0` |
| `rmswell` | one or two whole numbers, such as `1.0` |
| `zgy` | a whole number, such as `3` |
| `sgz` | three whole numbers, such as `0.5.1` |
| `lis`, `zmap`, `irap`, `vds`, `grdecl`, `eclipse`, `eclipsedeck`, `shapefile` | none: their files declare no version, and a rule for them alone names none |

## Vocabularies

```yaml
vocabularies:
  approved_curves: [DEPT, GR, RHOB]
  contractors: [ACME LOGGING, BETA WIRELINE]
```

A check names one with `vocabulary: approved_curves`. Its values may be text or
numbers. The built-in vocabulary `iso3166_alpha2` holds the 249 ISO 3166-1
alpha-2 country codes. A list a business keeps outside the pack, or that is
long, is better a [dataset](master-data.md).

## Parameters

A parameter is a value a pack's rules read by name, so a business sets its
tolerances without copying the rules that use them.

```yaml
parameters:
  depth_tolerance:
    default: 0.001
    description: How far the first and last index values may be from STRT and STOP
```

| Key | Means |
| --- | --- |
| `default` | The value its rules read when neither another pack nor the run sets one: a number, a text, a boolean or a list |
| `description` | What it is, and what a business would set it to |

A check reads a parameter as a whole value: `'${depth_tolerance}'` in its own
pack, `'${las.depth_tolerance}'` in another. A `${` inside a longer text is an
error, so a parameter is never half read. An expression reads it as
`$param.depth_tolerance` or `$param.las.depth_tolerance`.

A run's value (`--set las.depth_tolerance=0.01`) wins over an override, which
wins over the default. Two packs that override one parameter to different values
are refused. A name no pack declares is an error wherever it is written, so a
misspelt setting never silently does nothing. A business's pack sets a
parameter of the built-in library the same way, by its full name
(`{ parameter: las.td_tolerance, value: 1 }`); the MCP server's
`ssqc_rule_library` tool lists them (`show: parameters`), each with its default
and the rules that read it. A limit of one meaning has one name in every pack
that has it (`max_md`, `td_tolerance`, `elevation_tolerance`), and each pack
holds its own: a business whose wells are at most 9000 m deep sets
`las.max_md` and `witsml.max_md`, and those of the other formats it
receives. A parameter changes only the rules that read it and run: when they
are in the Extended group, turn on their subgroups too ([Groups and the
default set](#groups-and-the-default-set)). A value set for a parameter is of
the kind its default is (a number for a number), or it is refused.

## Groups and the default set

Every rule is in a group and a subgroup, which a run names to say what it
runs. The built-in library has two groups:

| Group | Holds | Runs |
| --- | --- | --- |
| `Standard` | The rules of each format's published standard, in subgroups that follow the standard's own sections (`~Version section`, `~Well section` and `~Curve section` of LAS; `Binary header` and `Textual header` of SEG-Y), and the rules every file is held to (`File`, `Naming`, `Structure`, `Data`) | By default |
| `Extended` | Rules of our own, inspired by the data-quality rules of industry standards such as PPDM, in subgroups by subject (`Well depths`, `Units of measure`, `Directional surveys`, `Coordinates and coordinate systems`, and more). Each fails as a warning | When chosen |

A run that names no group and no subgroup runs the default set: every rule
not written `enabled: false`, which is the `Standard` group and the rules of a
business's own packs. A name after `+` adds a group or a subgroup to the
default set, every rule of it, off by default or not; a name after `-` leaves
one out of it. A name alone says exactly what runs: the rules of the groups
and subgroups named alone, a rule chosen when either its group or its subgroup
is named, which `+` and `-` then change. Where a rule's subgroup and its group
are both named, its subgroup decides, as the nearer of the two:

| Run | Runs |
| --- | --- |
| `ssqc check ./delivery` | The default set |
| `--group +Extended` | The default set and every Extended rule |
| `--group=-Acme` | The default set without the business's group `Acme` |
| `--group +Extended --subgroup='-Units of measure'` | The default set and every Extended rule but those of `Units of measure` |
| `--subgroup '+Well depths'` | The default set and the `Well depths` subgroup of `Extended` |
| `--group Standard --subgroup 'Well depths'` | The standard rules and the `Well depths` subgroup of `Extended` |
| `--group Standard,Extended` | Every active rule of the library, and none of the business's own |
| `--subgroup 'Well depths'` | The `Well depths` subgroup alone |

The screen of the command line chooses the groups this way: `e` offers the
groups with rules for the formats of the files, and a group switched on or off
is `+name` or `-name` ([Choosing the
groups](command-line.md#choosing-the-groups)). `SSQC` names them the same way
(`GROUPS = '+Extended'`, `GROUPS = 'Standard', SUBGROUPS = 'Well depths'`),
and so do the service, the Python and Node.js packages and the MCP server's
`ssqc_check`. A run's statuses still apply (`--status`), and so do the
overrides of its packs: a rule an override turns off stays off when a run
names its group. `--test` names rules by their ids, which run whether or not
they are in the default set. A group's or a subgroup's name never begins with
`+` or `-`, and has no comma in it.

A business keeps rules that run only when chosen the way the library keeps
`Extended`: a pack, or a file of one, writes `enabled: false`, and a group of
its own (`group: Partner checks`). The screen then offers that group, off
until it is switched on, beside the library's.

A business that wants a subgroup of `Extended` in every run turns it on in
its own pack, with an override (see [Overrides](#overrides)), rather than
naming it each time:

```yaml
overrides:
  - { group: Extended, subgroup: 'Well depths', enabled: true }
  - { group: Extended, subgroup: 'Units of measure', enabled: true }
```

The groups and subgroups, with how many rules each holds and how many run by
default, are listed by the MCP server's `ssqc_rule_library` tool
(`show: groups`) and, for one format, by `ssqc rules list --as las --group
Standard,Extended`. A pack's own rules are in the default set unless it
writes `enabled: false` on them or on their file, as the Extended files do.
Give every file of a pack its `group` and `subgroup`, as the library does: a
rule with no group runs in the default set, but a run that names groups can
choose it only by its id (`--test`).

## Overrides

An override changes the rules or the parameters of any pack, built-in or not,
without copying them: one rule, every rule of a group or a subgroup of the
library, or one parameter. The built-in library is meant to be used this way:
take what it checks, and change what does not suit the business.

| Written | Does |
| --- | --- |
| `{ rule: core.file.name_characters, severity: error }` | The rule fails with this severity |
| `{ rule: las.well.uwi, enabled: false }` | The rule does not run, also when a run names its group |
| `{ group: Extended, enabled: true }` | Every rule of the group runs, in every run that does not name its own groups |
| `{ group: Extended, subgroup: 'Well depths', enabled: true }` | The rules of that subgroup of the group run |
| `{ group: Extended, severity: info }` | Every rule of the group fails with this severity |
| `{ group: Standard, subgroup: '~Parameter section', enabled: false }` | No rule of that subgroup of the group runs |
| `{ subgroup: '~Well section', severity: error }` | Every rule of the subgroup, in whatever group, fails with this severity |
| `{ group: Extended, pack: las, severity: error }` | The same, for the group's rules of pack `las` alone |
| `{ parameter: las.depth_tolerance, value: 0.01 }` | The parameter has this value |

| Key | Means |
| --- | --- |
| `rule` | The id of the one rule changed |
| `group` | Instead of a rule: every rule of this group is changed |
| `subgroup` | Instead of a rule: every rule of this subgroup is changed; of the group named beside it, or of any group when none is |
| `pack` | With `group` or `subgroup`: only the rules of this pack are changed |
| `severity` | The severity the rules fail with instead |
| `enabled` | `false` turns the rules off, also when a run names them; `true` turns on rules written `enabled: false` (the `Extended` group), or what a broader override turned off |
| `parameter` | Instead of rules: the full name of a parameter, `<pack>.<name>` |
| `value` | The value the parameter is set to |

An override names one of three things: a `rule`; a `group`, a `subgroup` or
both, with `pack` to keep it to one pack's rules; or a `parameter`. A rule, a
group and a subgroup take `severity`, `enabled` or both, and a parameter takes
`value`. `pack` goes with a group or a subgroup alone, since a rule's id and a
parameter's full name already say their pack.

### Which override wins

Several overrides may name one rule. Each of its severity and whether it runs
is decided by the most specific override that gives it:

1. the rule's own (`rule`);
2. then its subgroup's (`subgroup`, with or without `group`);
3. then its group's (`group` alone).

Of two overrides of one level, the one kept to a pack (`pack`) wins, and then
the one that names the group beside its subgroup. So a business can turn a
whole group on and keep one subgroup of it off:

```yaml
overrides:
  - { group: Extended, enabled: true }
  - { group: Extended, subgroup: 'Units of measure', enabled: false }
```

or turn one rule of a group on, and raise it:

```yaml
overrides:
  - { rule: las.extended.readings_within_logger_td, enabled: true, severity: error }
```

A run chooses the groups and subgroups it runs; the overrides then decide each
chosen rule's severity and whether it runs, where they say, and a rule they
say nothing of runs as its file writes it (a rule written `enabled: false`
runs when the run named its group, its subgroup or its id). `enabled: true`
does not run a rule its status leaves out (`development`, `inactive`), nor one
the run leaves out by naming other groups, or with `--test`, `--exclude` or
`--min-severity`. The severity an override gives is the one `--min-severity`
compares. Only the overrides of the packs a run takes apply (`--packs`).

Names are compared ignoring case and the space around them, as a run's
`--group` and `--subgroup` compare them. These are errors, named with the pack
that wrote them and, where one is close, the name that was meant:

- an override of a rule, a parameter, a pack, a group or a subgroup no pack
  has, and of a group and a subgroup no one rule is in together; a rule or a
  group of a pack that is for another format is not an error;
- an override that names none of the three, or more than one of them, that
  gives `pack` with a rule or a parameter, or that changes nothing (a rule,
  a group or a subgroup with neither `severity` nor `enabled`, a parameter
  with no `value`);
- two overrides that set one thing differently: one rule, or one group,
  subgroup and pack, given two severities or turned both on and off, as two
  packs setting one parameter to different values are. Setting it again to
  the same value is not an error.

The MCP server's `ssqc_rule_library` tool lists what there is to change: the
library's rules, its groups and subgroups with their rules counted
(`show: groups`), and its parameters with their defaults and the rules that
read them (`show: parameters`). `ssqc rules list --as las --rules <suite>`
lists the rules a check would then run, each with the group, the subgroup and
the severity the overrides leave it with.

## Reading YAML

YAML is read strictly:

- `true` and `false` are the only booleans, so a country code such as `NO`
  stays text.
- A number written with a leading zero, such as `007`, stays text.
- `null`, `Null`, `NULL` and `~` are no value: quote a value that is the word
  `NULL` (`null_values: ['NULL']`).
- Inside `{ }` and `[ ]` a comma ends the value, so quote a text that holds one:
  `{ default: 300, description: 'The highest we accept, in GAPI' }`.
- A pattern, an expression and a parameter (`'${max_gamma}'`) go in single
  quotes, where a backslash stands for itself.
- A key given twice in one mapping is an error, and so is a field a pack, a
  rule, an override or a check does not have.
- A file may hold one pack, a list of packs, or several YAML documents (`---`)
  each holding one or a list.
- A rule file is at most 16 MiB, and a `.yaml`, `.yml` or `.json` file: a file of
  another type is not read, whether a folder holds it or it is named on its own.

## Checking packs

```sh
ssqc rules check ./my-rules
ssqc rules list --as las --rules ./my-rules
```

`rules check` reads each file on its own (it parses and holds well formed
packs), then compiles them together beside the built-in library for every format
they are for, reading the datasets their rules use. A pack that is wrong is
refused with the file, the pack, the rule and what is wrong. `rules list` shows
the rules a check of one format would run, in the order it runs them. Run
`rules check` in the CI of a rules repository so a wrong pack never reaches a
delivery.

`rules check` holds a pack to everything that is known without a file: its
keys and values, every check and its arguments, every expression and pattern,
the versions, map grids, datum transformations and units it names by a
constant, the reader options of each `part`, parameters and the kind of each
value set for them, overrides, datasets and lookups. What only a file says it
cannot know: whether a part holds a column a rule names, how many columns a
selector picks, and values read from the file. A rule that names a column the
file lacks is `not_applicable` and says which, so run a new suite once on a
file of each kind the business receives, keeping those:

```sh
ssqc check ./one-of-each --rules ./my-rules --outcomes not_applicable
```
