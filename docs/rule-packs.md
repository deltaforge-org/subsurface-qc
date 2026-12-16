# Rule packs

A rule pack is what a business writes to say what a good file is. It is YAML
1.2 (JSON is read the same way), kept in a repository of rules, so every change
to a rule is reviewed, kept in its history and can be rolled back. The built-in
library is written in exactly this form.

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
| `formats` | list | no | The formats its rules are for; every format when there are none. Names: `las`, `segy`, `dlis`, `segd`, `ukooa`, `bingrid`, `p2nav`, `lis`, `witsml`, `resqml`, `zmap`, `irap`, `rmswell`, `zgy`, `sgz`, `vds`, `ags4`, `grdecl`, `roff`, `eclipse`, `eclipsedeck`, `shapefile`, `geotiff` |
| `group`, `subgroup`, `status` | text | no | Defaults for the rules of this file that do not give their own |
| `vocabularies` | mapping | no | Named lists of values its checks name with `vocabulary` |
| `parameters` | mapping | no | Values its rules read by name, each with a default |
| `datasets` | mapping | no | Master data its rules check files against ([Master data](master-data.md#datasets)) |
| `lookups` | mapping | no | How a file finds its row of a dataset ([Master data](master-data.md#lookups)) |
| `rules` | list | no | Its rules |
| `overrides` | list | no | Changes it makes to other packs' rules and parameters |

A key the pack does not have is an error, naming the pack and the key.

### A pack in several files

A pack can be spread over several files, each with the same `pack` name, so a
library keeps `rules/las/1-version.yaml` and `rules/las/4-data.yaml` as one
pack `las`. A file's `group`, `subgroup` and `status` are the defaults of its own
rules, so a file says once which group it is. The files of one pack may repeat
its title, description, version and formats but not contradict them. A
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
| `group`, `subgroup` | text | no | Where it sits in a library, which a run can be limited to; no comma in them |
| `status` | `active`, `inactive`, `development` | no | `active` (the default) runs; `inactive` is kept but not run, its id never reused; `development` runs only when a run asks for it |
| `reference` | text | no | The standard, section or document it comes from, carried into each finding |
| `remediation` | text | no | What to do when it fails, said to whoever fixes the file, carried into each finding |
| `formats` | list | no | The formats it is for, within its pack's |
| `versions` | list | no | The versions of a format's standard it is for (`['3.0']`); a file of another version is `not_applicable` |
| `when` | condition | no | A condition the file must meet for the rule to apply at all |

### `when`

A rule applies to a file only when its `when` holds; otherwise it is
`not_applicable`, saying why. It is written in one of two ways.

As an expression ([Expressions](expressions.md)), the most flexible:

```yaml
when: '$lookup.well.OFFSHORE = "Y" and not empty($header.parameter.EKB)'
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
misspelt setting never silently does nothing.

## Overrides

An override changes a rule or a parameter of any pack, built-in or not:

| Written | Does |
| --- | --- |
| `{ rule: core.file.name_characters, severity: error }` | The rule fails with this severity |
| `{ rule: las.well.uwi, enabled: false }` | The rule does not run |
| `{ parameter: las.depth_tolerance, value: 0.01 }` | The parameter has this value |

An override names a `rule` (with `severity`, `enabled` or both) or a
`parameter` (with `value`), never both. An override of a rule or a parameter no
pack has is an error.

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
- A rule file is at most 16 MiB.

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
