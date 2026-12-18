# Check kinds

A rule's `check` is a mapping with a `kind` and that kind's arguments, and
nothing else: an argument a kind does not take is refused, naming the rule and
the argument. This page lists every kind and every argument.

```yaml
check: { kind: value_range, columns: [GR], min: 0, max: '${max_gamma}' }
```

Any argument may be a parameter, written as the whole value `'${name}'` (a
parameter of the rule's own pack) or `'${pack.name}'`; see
[Rule packs](rule-packs.md#parameters). An expression reads a parameter as
`$param.name` instead.

## Common arguments

These appear on many kinds and mean the same everywhere.

### Header fields: `field`, `fields`, `left`, `right`, `null_field`, `step_field`

A header field is named by a mapping of what it has. Every field that has all
of what is given is meant; a key left out matches any field.

| Key | Means |
| --- | --- |
| `section` | The part of the header: a LAS section (`version`, `well`, `curve`, `parameter`, or the `~` line as written), a SEG-Y `binary header` or `textual header`, a DLIS set type (`ORIGIN`, `PARAMETER`, `DLIS-CONTEXT`), a SEG-D `general header` or `channel set`, a ZMAP+ or Irap `grid`, an RMS well `well` or `log`, a LIS record name, a P1 or P6 record as its records view names it (`H0100` of a P1/90 file, `HC,0,0,0` of a P1/11 or P6/11 file) |
| `name` | The field's name or mnemonic; a DLIS attribute label; a P1 or P6 record's description |
| `object` | The object the field is of, where the header is made of objects (a DLIS object name) |
| `line` | The line it is on, where the header is lines (a SEG-Y card image, counted from 1) |

`{ section: well, name: UWI }` is the LAS `~Well` field `UWI`. Names and
sections are matched ignoring case. A format whose reader has no header view
makes every header rule `not_applicable`; [Headers](how-qc-works.md#headers)
lists the formats that have one.

`null_field` names the field that holds the file's null, such as the LAS
`{ section: well, name: 'NULL' }`: a header value equal to it is no value.

### Columns: `columns`, `column`, `left`, `right`

Columns of a part are named as the file names them, ignoring case, or chosen
with a selector:

| Selector | Means |
| --- | --- |
| a name | That column: `GR`, `T2-DIST` (a name is also matched once both are reduced to letters, digits and `_`) |
| `$first` | The first column: the index of a log |
| `$numeric` | Every numeric column |
| `$numeric_except_first` | Every numeric column but the first |
| `$text` | Every text column |
| `$all` | Every column |
| `$mnemonic:<name>` | Every column whose name is a spelling of a curve mnemonic of the vocabulary: `$mnemonic:INCL` is `INCL`, `DEVI`, `INC` or `HDEV`, whichever the file writes. A name written plainly matches that name only |
| `$quantity:<name>` | Every column whose name is a curve mnemonic of that quantity in QC's mnemonic vocabulary: `$quantity:porosity`, `$quantity:density`, `$quantity:pressure`. The quantities are `depth`, `time`, `radioactivity`, `resistivity`, `porosity`, `density`, `acoustic`, `geometry`, `potential`, `photoelectric`, `temperature`, `pressure`, `force`, `drilling`, `saturation`, `permeability` and `casing_integrity`. The vocabulary holds the mnemonics whose meaning shared practice settles, and a formation tester's gauge curves each cited to the published log that defines it: `AQAP`, `FSAP`, `ASAP` and `BSG1` are pressure, `AQAT`, `FSAT` and `ASAT` temperature, `ETIM` time |
| `$match:<pattern>` | Every column whose name matches a regular expression, ignoring case: `$match:^axis_[0-9]+$` for however many axes a volume has |

A kind that takes one `column` takes a name or `$first`.

A list of names and selectors means every column any of them picks, each
once. A kind on values (`null_fraction`, `value_range` and the others under
[Values](#values)) judges those columns, and is `not_applicable` when none
picks any (`none of $text is a column of the part`). `column_present` counts
each entry of its list: a name is there when the part has that column, a
selector when it picks at least one, and `require: all` needs every entry
while `any` needs one. `column_absent` holds when no entry picks a column.

The vocabulary `$mnemonic:` and `$quantity:` read, every mnemonic with its
spellings by quantity, is listed by the MCP server's `ssqc_rule_library` tool
with `show: mnemonics`. A LAS log's part, as a rule reads it, holds its curves
alone: the well header and parameters a table can repeat on each row are read
by the header rules where the file writes them.

A column is numeric or text as its reader types it: a LAS 3.0 curve by the
format its description declares (`{F}`, `{E}` and `{I}` numeric, `{S}` and a
date pattern text), any other LAS curve as text when most readings of its
first rows are not numbers, a DLIS channel by its representation code, and a
column of a fixed table by its standard. `ssqc metadata <file> --parts`
shows each column's type.

A column that holds a list on each row (the samples of a trace, the values of
an array channel, a GeoTIFF tag's values) is judged item by item by the kinds
on values: `value_range`, `value_in`, `value_not_in`, `value_matches`,
`value_date`, `text_holds_numbers`, `null_fraction` and `reference_resolves`.
A finding places such a value by its row and its item, as in
`SAMPLES row 12 item 300: 9999`. The kinds that read one value of a row
(`monotonic`, `regular_step`, `end_matches_header`, `column_matches_header`,
`flat_run`, `spike`, `unique`, `columns_compare`, `row_assert`, and `where`)
take columns of single values, and are `not_applicable` on a list column.

### The part: `part`

A file can hold several parts: the log of a LAS file, the tags of a GeoTIFF, a
group of an AGS4 file. A data check reads the part its format reads by default,
or the part its `part` names: the reader options that read it alone, as the
contents view lists them.

```yaml
part: { tags: 'true' }          # GeoTIFF tags
part: { group: UNIT }           # an AGS4 group
part: { records: 'true' }       # UKOOA records
part: { log_data: 'true' }      # WITSML log data
part: { object: well/wellDatum } # the datums of WITSML wells
part: { keywords: PORO }        # GRDECL arrays
```

A rule on a part the file does not hold is `not_applicable`. A part's options
the reader refuses are refused when the rules are compiled, naming the part.

### Rows: `where`

A check that looks at rows one by one takes `where`: the rule is held only to
the rows it chooses. So does an `assert` that reads statistics of a part
(`$stat`), whose statistics are then of the rows chosen (see
[`assert`](#assert)). `where` sits beside the check's other arguments. It is a
condition written as an expression over the row's columns, or one condition on
a column, or a list of them that must all hold.

Written as an expression ([Expressions](expressions.md#the-rows-of-a-part)),
its bare names are the row's columns, and it may also read the file's header,
the file, the rows its lookups found and the pack's parameters:

```yaml
check:
  kind: value_range
  columns: [SW]
  min: 0
  max: 1
  where: 'not empty(PHIE) and DEPT >= $header.well.STRT'
```

A row the expression cannot be decided on (a value that is not a number where
a number is computed with, a division by zero) is not chosen, and the rule is
then `not_evaluated`, naming how many rows and why, since the rows it is held
to are not known. Written as conditions on columns:

| Key | Means |
| --- | --- |
| `column` | The column the condition is on: a name or `$first` |
| `in` | The value is one of these |
| `not_in` | The value is none of these; a row without a value is `not_in` any list |
| `pattern` | The value matches this regular expression |
| `case_insensitive` | Case is ignored unless this is `false` |

A condition gives exactly one of `in`, `not_in` and `pattern`. A row with no
value is not `in` a list and matches no pattern. A `where` on a column the part
does not have makes the rule `not_applicable`, and so does one on a column that
holds a list on each row. Kinds that look at the columns alone, `data_readable`,
`reader_note` and an `assert` that reads no `$stat` take no `where`.

```yaml
check:
  kind: row_count
  min: 1
  part: { tags: 'true' }
  where: { column: tag, in: [34735] }
```

### Lists of values: `in`, `vocabulary`, `dataset`, `case_insensitive`

A kind that holds values to a list takes the values written out (`in`), a named
list (`vocabulary`: a pack's own, or the built-in `iso3166_alpha2`), a
dataset's column (`dataset: wells.UWI`, see [Master data](master-data.md)), or
several of them. Values match ignoring case unless `case_insensitive: false`,
and as numbers where both read as numbers: `-999.2500` is `-999.25`, `1.0` is
`1`. A list may hold numbers and text alike: `in: [1, '2', 5.0, true]`.

### Comparisons: `compare`

`header_fields_compare` and `columns_compare` take `compare`, how the left
stands to the right: `equal`, `not_equal`, `less`, `less_or_equal`, `greater` or
`greater_or_equal`, with a `tolerance` (a number, 0 or more, 0 by default) within
which two numbers are the same.

## File and name

### `file_name_matches`

The file's name, without its folder, matches a pattern, and each named part of
it is what its rule says.

| Argument | Type | Default | Means |
| --- | --- | --- | --- |
| `pattern` | regular expression | required | Over the whole name: anchor it with `^` and `$` |
| `case_insensitive` | boolean | `false` | Whether the pattern ignores case |
| `captures` | mapping | none | For each named group of the pattern, what it must be: `in`, `vocabulary`, `dataset`, `case_insensitive` (default `true`) and `date` (a `strftime` format the part must be a calendar day in) |

```yaml
check:
  kind: file_name_matches
  pattern: '^(?P<country>[A-Z]{2})_(?P<well>[A-Z0-9-]+)_(?P<date>\d{4}-\d{2}-\d{2})\.las$'
  captures:
    country: { vocabulary: iso3166_alpha2 }
    well: { dataset: wells.WELL_NAME }
    date: { date: '%Y-%m-%d' }
```

### `file_name_forbids`

The file's name does not contain a pattern. `pattern`, `case_insensitive`.

### `path_matches`

The file's path matches a pattern. `pattern`, `case_insensitive`.

```yaml
check: { kind: path_matches, pattern: '[\\/]well_logs[\\/][^\\/]+$' }
```

### `file_size`

The file's size is within bounds. `min_bytes`, `max_bytes`; at least one.

### `extension_in`

The file's extension is one of `extensions`, written without the dot, case
ignored. `$format` is every extension of the format the file is read as. A `#`
in an extension is any digit, so `x####` is `X0010`.

### `unique_in_folder`

No other file of the delivery shares this file's `by`: `content` (its bytes, by
SHA-256; only files of the same size are hashed) or `name` (its name, without
its folder).

### `ends_with_line_end`

The file's last byte is a line end. Takes nothing.

## Structure

### `readable`

The file reads as its format: its version and its parts can be read, and it
holds something besides its header. Takes nothing.

### `version_declared`

The file declares a version of its standard. Takes nothing.

### `version_in`

The file declares one of `versions`, compared as the format compares versions
(`2.0` is `2`).

### `part_present`

The file holds a `part` of this name, as its contents view lists it
(`GRIDHEAD`, `header_lines`, `tags`).

## Header

### `header_field_present`

The header has the fields, each with a value.

| Argument | Type | Default | Means |
| --- | --- | --- | --- |
| `fields` | list of fields | required | The fields |
| `require` | `all` or `any` | `all` | Every one, or any one |
| `non_empty` | boolean | `true` | Whether a field without a value counts as absent |
| `reject_values` | list | none | Values that count as no value |
| `null_field` | field | none | The field holding the file's null, whose value counts as no value |

### `header_field_absent`

None of `fields` is in the header.

```yaml
check: { kind: header_field_absent, fields: [{ section: well, name: API }] }
```

### `header_field_matches`

A field's value matches a pattern. `field`, `pattern`, `case_insensitive`
(default `false`). Every field the reference names that has a value is judged.

### `header_field_range`

A field's value is a number within bounds.

| Argument | Type | Default | Means |
| --- | --- | --- | --- |
| `field` | field | required | A field, or a `section` alone for every field of it |
| `min`, `max` | number | none | The bounds; at least one |
| `unit` | unit of length | none | The unit `min` and `max` are in: `m`, `cm`, `mm`, `km`, `ft`, `ftus`, `in`, `0.1 in`. Given, each field is converted from the unit it declares, and a field in no unit of length is not judged |
| `null_field` | field | none | The file's null, whose value is no value |

### `header_field_in`

A field's value is one of a list. `field`, `in`, `vocabulary`, `dataset`,
`case_insensitive` (default `true`).

### `header_field_date`

A field's value is a date in one of `formats` (`strftime`, as `%d-%b-%Y`), and,
with `earliest` or `latest` (a day `YYYY-MM-DD`, or `today`), a date between
them. `today` is the day of the run, with a day allowed either side. With a
bound, a value that is not a date in `formats` is left to a rule without one, so
a file is not told twice.

### `header_field_matches_file_name`

A field's value is what a named part of the file's name says.

| Argument | Type | Default | Means |
| --- | --- | --- | --- |
| `field` | field | required | The field |
| `pattern` | regular expression | required | Over the file's name |
| `capture` | text | required | The named group of the pattern |
| `case_insensitive` | boolean | `false` | Whether the pattern ignores case |
| `compare` | `exact`, `case` or `alnum` | `alnum` | Character for character; ignoring case; or ignoring case and every character that is not a letter or a digit (`15/9-F-11` is `15_9_f_11`) |

```yaml
check:
  kind: header_field_matches_file_name
  field: { section: well, name: WELL }
  pattern: '^(?P<well>.+)_[0-9]{4}\.las$'
  capture: well
```

### `header_names_unique`

No name occurs twice in a `section` of the header.

### `header_fields_compare`

One header field's number stands to another's as `compare` says. `left`,
`compare`, `right`, `tolerance`, `null_field`. Two fields in different units of
length are compared in metres, and so is the tolerance; two in units that are
not both lengths are not compared and the rule does not apply, nor do a field
that declares a unit and one that declares none. Two fields that declare no
unit are compared as the numbers they are. A field the header does not have,
or that holds the null, makes the rule `not_applicable`.

```yaml
check:
  kind: header_fields_compare
  left: { name: EGL }
  compare: less
  right: { name: EKB }
  null_field: { section: well, name: 'NULL' }
```

## Columns

### `column_present`

`columns` are there; `require: all` (the default) or `any`. `part`.

### `column_absent`

`columns` are not there. `part`.

```yaml
check: { kind: column_absent, columns: [TEST, DUMMY] }
```

### `columns_allowed`

Every column is one of a list.

| Argument | Type | Default | Means |
| --- | --- | --- | --- |
| `allowed` | list | none | The names allowed |
| `vocabulary` | text | none | A vocabulary of the names allowed |
| `dataset` | dataset column | none | A dataset's column of the names allowed: a curve dictionary, `curves.MNEMONIC` |
| `ignore` | list | none | Columns not judged |
| `units` | mapping | none | The unit of each allowed name, said in a suggestion |
| `suggest` | boolean | `true` | Whether a column not allowed is given the nearest allowed names |
| `part` | part | default | |

At least one of `allowed`, `vocabulary` and `dataset`.

```yaml
check:
  kind: columns_allowed
  allowed: [DEPT, GR, RHOB, NPHI]
  units: { DEPT: M, GR: GAPI, RHOB: G/C3, NPHI: V/V }
```

### `column_unit_declared`

`columns` declare a unit. `part`.

### `column_unit_is`

Each column declares the unit given for it: `units: { DEPT: M, GR: GAPI }`.
`part`.

```yaml
check: { kind: column_unit_is, units: { DEPT: M, GR: GAPI } }
```

## Values

### `data_readable`

The part reads to its end. `part`. No `where`.

### `reader_note`

The reader read past something no more than `max` times (0 by default). `note`
is the reader's code: `las.non_numeric_readings`, `las.rows_left_out`,
`las.other_log_tables`, `las.short_rows`, `las.absent_readings`,
`las.run_together_rows`, `grdecl.operations_not_applied`. `part`. No `where`.

### `row_count`

The part has from `min` to `max` rows. `part`. A part whose file states its rows
(a SEG-Y trace count) is decided without reading it, unless the rule has a
`where`, which counts the rows chosen.

### `null_fraction`

The share of each column's values that are null, from 0 to 1, is from `min` to
`max`. `columns`, `part`. A list column's values are its items, and a row whose
list is null or empty is one value it lacks.

### `value_range`

Values are numbers from `min` to `max`. `columns`, `part`; `units`: only the
columns that declare one of these units are judged.

### `value_in`, `value_not_in`

Values are one of a list (`value_in`), or none of it (`value_not_in`).
`columns`, `in`, `vocabulary`, `dataset`, `case_insensitive` (default `true`), `part`.

```yaml
check: { kind: value_in, columns: [ZONE], in: [BRENT, STATFJORD] }
```

```yaml
check: { kind: value_not_in, columns: [$text], in: [TBD, UNKNOWN, 'N/A'] }
```

### `value_matches`

Text values match `pattern`. `columns`, `case_insensitive` (default `false`),
`part`.

### `value_date`

Text values are dates in one of `formats`. `columns`, `part`.

```yaml
check: { kind: value_date, columns: [SAMPLE_DATE], formats: ['%Y-%m-%d', '%d-%b-%Y'] }
```

### `monotonic`

A `column` only goes one way. `direction`: `increasing`, `decreasing` or
`either` (the default: the way its first two different values go); `strict`
(default `true`): a repeated value fails. `part`.

### `regular_step`

A `column` goes up or down by one step: `step`, or the value of `step_field`
(the LAS `STEP`). `tolerance` is how far from the step is still the step, as a
share of it (0.01 by default). `part`.

### `end_matches_header`

A `column`'s `first` or `last` value (`end`) is what a header `field` says,
within `tolerance` (0 by default). `part`.

### `column_matches_header`

Every value of a `column` is what a header `field` says, within `tolerance`.
`part`.

```yaml
check:
  kind: column_matches_header
  column: BS
  field: { section: parameter, name: BS }
  tolerance: 0.001
```

### `flat_run`

No value of `columns` repeats on more than `max_run` rows in a row. `part`.

```yaml
check: { kind: flat_run, columns: [GR, RHOB], max_run: 50 }
```

### `spike`

No value of `columns` stands out from its neighbours by more than `threshold`,
in the column's unit. `part`.

```yaml
check: { kind: spike, columns: [RHOB], threshold: 0.5 }
```

### `unique`

No two rows share a key of `columns`. `max_keys` is the most keys held to check
it (1,000,000 by default); past it the rule is `not_evaluated`. `part`.

### `text_holds_numbers`

A text column of `columns` does not hold only numbers: `sample` values of each,
1 to 1000 (5 by default), are looked at. `part`.

```yaml
check: { kind: text_holds_numbers, columns: [$text], sample: 20 }
```

### `columns_compare`

On every row, one column's number stands to another's as `compare` says.
`left`, `compare`, `right` (each a name or `$first`), `tolerance`, `part`.

### `reference_resolves`

Every value of `columns` is listed in a column of a part of the same file, the
`target`: `{ part, column, where }`. `case_insensitive` (default `false`);
`max_keys` (1 to 100,000,000; 1,000,000 by default) is the most values of the
list held, past which the rule is `not_evaluated`. A file that does not hold the
target part lists nothing, so every value fails.

```yaml
check:
  kind: reference_resolves
  columns: [unit]
  target: { part: { group: UNIT }, column: UNIT_UNIT }
```

A key of several columns is looked up as one: give the target `columns`, one
for each of the rule's `columns` in the same order, in place of `column`. Each
row's values of the rule's columns together must be a row's values of the
target's columns. A row whose key lacks a value is passed over (whether every
row has one is a `null_fraction` rule), and a key's columns are named columns
of single values.

```yaml
check:
  kind: reference_resolves
  columns: [LOCA_ID, SAMP_TOP, SAMP_REF]
  part: { group: SPEC }
  target: { part: { group: SAMP }, columns: [LOCA_ID, SAMP_TOP, SAMP_REF] }
```

A value looked up in master data, rather than in the same file, is `value_in`
with a `dataset`, or a lookup.

## Master data and expressions

### `lookup_found`

A lookup finds the file's row of its dataset. `lookup`: the lookup's name.
Passes saying where the row is, fails naming the values tried and the nearest
values of the key, or naming the rows found when there are several, and is
`not_applicable` when the file gives nothing to find the row by. See
[Master data](master-data.md#lookups).

```yaml
check: { kind: lookup_found, lookup: well }
```

### `assert`

A condition the file must meet, written as an expression in `that`: over its
header (`$header`, `$unit`), the file (`$file`), the rows its lookups found
(`$lookup`) and the pack's parameters (`$param`). Passes when it holds, fails
when it does not with every value it read in `observed`. See
[Expressions](expressions.md).

```yaml
check:
  kind: assert
  that: 'metres($header.well.STOP, $unit.well.STOP) <= $lookup.well.TD_M'
```

An `assert` may also read what a part's rows hold: a statistic of one of its
columns, `$stat.<column>.<statistic>`, or how many rows it has, `$stat.rows`
([Expressions](expressions.md#statistics-of-a-part)). Such a rule is decided
once the part has been read, in the same pass as the part's other rules, and
`part` names the part where it is not the one the format reads by default.
This is how a header is held to the data it describes:

```yaml
check:
  kind: assert
  that: '$stat.$first.max <= number($header.parameter.TDL)'
```

```yaml
check:
  kind: assert
  that: '$stat.CORB.max <= number($header.parameter.TDD)'
  part: { section: core }
```

A column the part does not have makes the rule `not_applicable`; a selector
that means several columns, or a part that cannot be read to its end, makes it
`not_evaluated`.

`$stat.<column>.min_at` and `.max_at` are the part's index (its first column)
on the row where the column's least, or greatest, number was first read, so a
rule can say where along a log or a test its extremes are. Whether an order of
extremes holds depends on what the record is, so such a rule is written for
the records it is true of: a buildup record reads its lowest pressure, at the
end of the drawdown, before its highest, while a whole pretest record starts at
hydrostatic pressure, its highest. For a business that keeps its buildup
records apart:

```yaml
check: { kind: assert, that: '$stat.AQAP.min_at < $stat.AQAP.max_at' }
```

| Argument | Type | Default | Means |
| --- | --- | --- | --- |
| `that` | expression | | The condition |
| `part` | | | The part whose rows its `$stat` statistics are of, where not the format's default part |
| `each` | selector, or a list of them | | The columns the condition is judged for, one at a time, each written in it as `$each`: `$stat.$each.<statistic>`, `` unitOf(`$each`) `` |

With `each`, the condition is judged once for every column the selectors
choose, and the rule fails once for every column it does not hold for, the
finding naming each such column and what was read of it
(`flat: $stat.flat.min is 0; $stat.flat.max is 0`). A column it cannot be read
of, such as a column of text for `min`, is not judged:

```yaml
check:
  kind: assert
  that: '$stat.$each.min < $stat.$each.max'
  each: $numeric_except_first
```

And for every pressure curve of such a buildup record:

```yaml
check:
  kind: assert
  that: '$stat.$each.min_at < $stat.$each.max_at'
  each: ['$quantity:pressure']
```

An `assert` may ask whether its part holds a column, `hasColumn(column)` with
a name or any selector, and so may a rule's `when`, of the part the rule
reads ([Expressions](expressions.md#whether-a-part-holds-a-column)):

```yaml
when: 'hasColumn(`$quantity:resistivity`)'
check: { kind: header_field_present, fields: [{ section: parameter, name: RMF }] }
```

An `assert` that reads `$stat` takes `where`, written as every rule writes it
(see [Rows](#rows-where)): its statistics, `$stat.rows` among them, are then of
the rows the `where` chooses, not of the whole part. This is how a statistic of
one interval, one zone or one kind of row is held to a bound:

```yaml
check:
  kind: assert
  that: '$stat.GR.mean <= 150'
  where: 'DEPT >= 2000'
```

```yaml
check:
  kind: assert
  that: '$stat.PHIE.max <= 0.4 and $stat.rows >= 10'
  where: { column: ZONE, in: [BRENT] }
```

The rows are chosen in the same pass that decides the part's other rules, and
the `where` may read the file as any `where` does, such as
`where: 'DEPT >= number($header.well.STRT) + 100'`. A `where` that chooses no
row gives the statistics of no rows, as a part with no rows does: `$stat.rows`
and every `count` and `nulls` are 0, and `first`, `last`, `min`, `max`, `sum`
and `mean` have no value. No value is not less or greater than anything, so
`$stat.GR.mean <= 150` fails then; a rule that should pass when nothing is
chosen says so: `$stat.rows = 0 or $stat.GR.mean <= 150`. A row the `where`
cannot be decided on is not chosen, and the rule is `not_evaluated`, naming how
many rows and why, as for every rule held to rows. A `where` on an `assert`
that reads no `$stat` is refused when the rules are compiled: an assert of the
file alone, or of the units the columns declare (`unitOf`), has no rows to
choose.

### `row_assert`

A condition every row of a part must meet, written as an expression in `that`
whose bare names are the row's columns. It may also read what `assert` reads:
the file's header, the file, the rows its lookups found and the pack's
parameters, each read once for the file. Use it for what holds between the
columns of a row: a computed value, a ratio, a product, a sum.

| Argument | Type | Default | Means |
| --- | --- | --- | --- |
| `that` | expression | | The condition. It reads at least one column of the row |
| `empty_values` | `skip`, `judge` | `skip` | `skip` passes over a row where a column the condition reads has no value, as every rule on values does; `judge` decides every row, for a condition that says itself what no value means (`empty`, `coalesce`) |
| `part` | | | The part it reads |

A row that does not meet the condition fails, and the finding quotes the
columns it read there: `row 120: BVW 0.31, PHIE 0.25, SW 0.4`. A row the
condition cannot be decided on (text where a number is computed with, a
division by zero) fails too, saying why. A column the part does not have makes
the rule `not_applicable`, and so does one that holds a list on each row.
`where` chooses the rows it is held to.

```yaml
check:
  kind: row_assert
  that: 'abs(BVW - PHIE * SW) <= 0.005'
  where: 'not empty(PHIE)'
```

```yaml
check:
  kind: row_assert
  that: 'KV / KH <= $param.max_anisotropy'
```

A condition may read the row before with `previous(column)`
([Expressions](expressions.md#functions)): the change from one survey station
to the next, a depth that must rise row after row. The first row has no row
before and is passed over.

```yaml
check: { kind: row_assert, that: 'abs(INCL - previous(INCL)) <= 1' }
```

The dogleg severity of a survey, from each station to the next, by the minimum
curvature method's `dogleg`, at most 3 degrees per 30 m. The course length is
the change of measured depth, in metres whatever unit the survey writes, and
the condition is written multiplied out, so two stations at one depth (a
repeated station) pass when they do not bend rather than divide by nothing. A
pack that declares a parameter writes `$param.<name>` in place of the 3:

```yaml
check:
  kind: row_assert
  that: >-
    dogleg(previous(INCL), previous(AZIM), INCL, AZIM) * 30
    <= 3 * abs(metres(MD, unitOf(MD)) - metres(previous(MD), unitOf(MD)))
```

On the stations of WITSML trajectories the columns are `md`, `incl` and `azi`,
with the unit of each row in `md_attr_uom`, and a document may hold several
trajectories, whose stations are rows of one part in turn; the rule keeps to
one trajectory by passing the first station of each:

```yaml
check:
  kind: row_assert
  that: >-
    trajectory_attr_uid != previous(trajectory_attr_uid)
    or dogleg(previous(incl), previous(azi), incl, azi) * 30
       <= 3 * abs(metres(md, md_attr_uom) - metres(previous(md), previous(md_attr_uom)))
  part: { object: trajectory/trajectoryStation }
```
