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
| `section` | The part of the header: a LAS section (`version`, `well`, `curve`, `parameter`, or the `~` line as written), a SEG-Y `binary header` or `textual header`, a DLIS set type (`ORIGIN`, `PARAMETER`, `DLIS-CONTEXT`), a SEG-D `general header` or `channel set`, a ZMAP+ or Irap `grid`, an RMS well `well` or `log` |
| `name` | The field's name or mnemonic; a DLIS attribute label |
| `object` | The object the field is of, where the header is made of objects (a DLIS object name) |
| `line` | The line it is on, where the header is lines (a SEG-Y card image, counted from 1) |

`{ section: well, name: UWI }` is the LAS `~Well` field `UWI`. Names and
sections are matched ignoring case. A format whose reader has no header view
makes every header rule `not_applicable`; [How QC works](how-qc-works.md#headers)
lists the formats that have one.

`null_field` names the field that holds the file's null, such as the LAS
`{ section: well, name: NULL }`: a header value equal to it is no value.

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
| `$quantity:<name>` | Every column whose name is a curve mnemonic of that quantity in QC's mnemonic vocabulary: `$quantity:porosity`, `$quantity:density` |

A kind that takes one `column` takes a name or `$first`.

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
part: { keywords: PORO }        # GRDECL arrays
```

A rule on a part the file does not hold is `not_applicable`. A part's options
the reader refuses are refused when the rules are compiled, naming the part.

### Rows: `where`

A check that looks at rows one by one takes `where`: the rule is held only to
the rows where every condition holds. `where` sits beside the check's other
arguments; it is one condition, or a list of them that must all hold.

| Key | Means |
| --- | --- |
| `column` | The column the condition is on: a name or `$first` |
| `in` | The value is one of these |
| `not_in` | The value is none of these; a row without a value is `not_in` any list |
| `pattern` | The value matches this regular expression |
| `case_insensitive` | Case is ignored unless this is `false` |

A condition gives exactly one of `in`, `not_in` and `pattern`. A row with no
value is not `in` a list and matches no pattern. A `where` on a column the part
does not have makes the rule `not_applicable`. Kinds that look at the columns
alone, `data_readable` and `reader_note` take no `where`.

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
not both lengths are not compared and the rule does not apply. A field the
header does not have, or that holds the null, makes the rule `not_applicable`.

```yaml
check:
  kind: header_fields_compare
  left: { name: EGL }
  compare: less
  right: { name: EKB }
  null_field: { section: well, name: NULL }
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
`max`. `columns`, `part`.

### `value_range`

Values are numbers from `min` to `max`. `columns`, `part`; `units`: only the
columns that declare one of these units are judged.

### `value_in`, `value_not_in`

Values are one of a list (`value_in`), or none of it (`value_not_in`).
`columns`, `in`, `vocabulary`, `dataset`, `case_insensitive` (default `true`), `part`.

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
