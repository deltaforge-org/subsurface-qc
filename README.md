# DeltaForge Subsurface QC

Quality control for incoming subsurface files, against rules you write down.

DeltaForge Subsurface QC reads each file of a delivery with the reader for its
format and holds it to rule packs. It looks at the file's name and the folder it was put
in, its size, whether it reads as its format at all, what its header declares,
and what its columns and values hold. It reports what it finds and never
changes a file. The result is a findings table with one row per rule per file.

This repository holds the documentation, the built-in rule packs and an
example pack. Release binaries and the container image will be published under
Releases; the first release has not been published yet. The source code is not
public.

## What is here

| Path | What it is |
| --- | --- |
| `rules/built-in/` | The rule packs DeltaForge Subsurface QC ships with: `core`, `las`, `segy` and `dlis` |
| `examples/rules/example.yaml` | An example of a business's own pack; every name and value in it is made up |

## Built-in packs

| Pack | For | What it holds |
| --- | --- | --- |
| `core` | every format | The file is not empty, has the extension of its format, has a portable name, has no namesake in the delivery, reads as its format and holds data |
| `las` | LAS 1.2, 2.0 and 3.0 | The version and well sections the Log ASCII Standard requires, a unique well identifier, unique curve names, an index curve with its unit, index values that are complete, in order and at the declared step, start and stop values that match the data, the departures from the standard the reader read past, no duplicate files, and a last line that ends |
| `segy` | SEG-Y | The declared revision, sample interval, samples per trace and measurement system, and a textual header written as card images |
| `dlis` | DLIS (API RP66 V1) | The declared version, an ORIGIN set naming the well, field and company, frames that read to their end, and no duplicate files |

The built-in packs hold only what follows from a published standard or from
the file's own declarations. Naming conventions, curve lists and plausible
ranges belong to a business, in a pack of its own. That pack can also change
the severity of a built-in rule, or turn it off, with `overrides`.

## Rule packs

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
```

A pack has a `pack` name, and every rule id in it begins with that name and a
dot. It may also have a `version`, a `title`, a `description`, the `formats`
it is for (every format when there are none), `vocabularies` (named lists of
values a check can refer to), its `rules` and its `overrides`. An override
names a `rule` of any pack and gives it a new `severity`, or `enabled: false`.

A rule has these fields:

| Field | What it holds |
| --- | --- |
| `id` | Unique, beginning with the pack's name and a dot |
| `title` | What the rule asks, as a statement |
| `severity` | `info`, `warning` or `error` |
| `category` | `file`, `naming`, `structure`, `header`, `data` or `business` |
| `dimension` | `completeness`, `validity`, `consistency`, `conformity`, `uniqueness`, `accuracy` or `integrity` |
| `description` | Optional: what the rule is about |
| `reference` | Optional: the standard or convention it comes from, carried into each finding |
| `remediation` | Optional: what to do when it fails, carried into each finding |
| `formats`, `versions` | Optional: the formats and format versions the rule is for |
| `when` | Optional: a condition on a header field, or on a named part of the file name |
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
| Header | `header_field_present`, `header_field_absent`, `header_field_matches`, `header_field_range`, `header_field_in`, `header_field_date`, `header_field_matches_file_name`, `header_names_unique` |
| Columns | `column_present`, `column_absent`, `columns_allowed`, `column_unit_declared`, `column_unit_is` |
| Values | `data_readable`, `reader_note`, `row_count`, `null_fraction`, `value_range`, `value_in`, `value_not_in`, `value_matches`, `value_date`, `monotonic`, `regular_step`, `end_matches_header`, `column_matches_header`, `flat_run`, `spike`, `unique`, `text_holds_numbers` |

A check on columns names them, or selects them with `$first`, `$numeric`,
`$numeric_except_first`, `$text`, `$all` or `$quantity:<name>`.

## Findings

| Column | What it holds |
| --- | --- |
| `file_path` | The file judged |
| `version` | The format version the file declares |
| `rule_id`, `pack`, `title` | The rule |
| `category`, `dimension` | What the rule looks at, and what it measures |
| `severity` | How much a failure matters, after any override |
| `outcome` | `pass`, `fail`, `not_applicable` or `not_evaluated` |
| `failures`, `checked` | How many things failed the rule, of how many it looked at, where it counts them |
| `observed`, `expected` | What was found and what the rule expected, in a few words |
| `message` | Why the rule came to its outcome |
| `examples` | The first places it failed: a row, a line, a column or a field |
| `reference`, `remediation` | From the rule |

`not_applicable` means the rule does not apply to the file: another version,
another kind of file, or a field or column the file does not have.
`not_evaluated` means the rule could not be run, because what it reads could
not be read.
