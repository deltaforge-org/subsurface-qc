# Expressions

An expression is a small formula a rule pack writes as text. It is how a rule
says something no fixed check kind says: that the kelly bushing a file declares
agrees with the well master, that a log of an offshore well has a drill floor
elevation, that the field in the header is the field of the well the file names.

Expressions are written in four places, and nowhere else:

| Where | What it gives | Example |
| --- | --- | --- |
| `check: { kind: assert, that: ... }` | A condition the file must meet. The rule passes when it holds and fails when it does not | `that: '$header.well.COMP = $lookup.well.OPERATOR'` |
| `when: '...'` on a rule | A condition the file must meet for the rule to apply at all. When it does not hold the rule is `not_applicable` | `when: '$lookup.well.OFFSHORE = "Y"'` |
| `where: '...'` on a dataset reference or a lookup | The rows of a dataset that count: a condition on the dataset's own columns | `where: 'STATUS != "PLUGGED"'` |
| `find_by:` lines of a lookup | Each line compares columns of a dataset with values of the file | `- UWI = upper(trim($header.well.UWI))` |

The language is small and fixed, with SQL's function names and behaviour where
SQL has them. It is the expression language of the osdu-delivery mappings,
carried over with its grammar, functions and rules. An expression is at most
2000 characters and nests at most 48 levels. It reads no clock and no random
source: a file is judged the same way every time it and the rules are the same.

Every expression is read when the rules are compiled, before any file is opened.
An expression that cannot be read is refused with the rule's id, where in the
expression the problem is, and what to write instead.

## What an expression reads

| Written | Reads | Allowed in |
| --- | --- | --- |
| `$header.well.UWI` | The value of a header field: its section, then its name | `that`, `when`, the right side of `find_by` |
| `$header.EKB` | The value of a header field by its name alone, in whatever section it is | `that`, `when`, `find_by` |
| `` $header.`binary header`.sample_format `` | A section or a name that holds a space or a hyphen, in backticks | `that`, `when`, `find_by` |
| `$unit.parameter.EKB` | The unit that header field declares (`F`, `M`, `GAPI`) | `that`, `when`, `find_by` |
| `$file.name` | The file's name, without its folder | `that`, `when`, `find_by` |
| `$file.path` | The file's path as it was listed | `that`, `when`, `find_by` |
| `$file.extension` | The file's extension, lower case, with `.gz` kept (`las`, `las.gz`) | `that`, `when`, `find_by` |
| `$file.size` | The file's size in bytes, a number | `that`, `when`, `find_by` |
| `$file.format` | The format the file is read as (`las`, `segy`, `dlis`) | `that`, `when`, `find_by` |
| `$file.version` | The version of its standard the file declares (`2.0`) | `that`, `when`, `find_by` |
| `$lookup.well.KB_M` | A column of the dataset row the lookup `well` found for the file | `that`, `when` |
| `$param.kb_tolerance` | A parameter of the rule's own pack, as the run sets it | everywhere |
| `$param.las.depth_tolerance` | A parameter of another pack, by its full name | everywhere |
| `STATUS`, `` `WELL NAME` `` | A column of the dataset row being decided. A name that holds a space, a hyphen or another character that is not a letter, a digit or `_` is written in backticks | `where`, the left side of `find_by` |
| `"FINAL"`, `'FINAL'` | Text. Escapes are `\\`, `\"`, `\'`, `\n`, `\t` and `\r` | everywhere |
| `12`, `12.5`, `1e3` | A number. Write `0.5`, not `.5`; a negative number is `-` before it | everywhere |
| `true`, `false` | True or false | everywhere |
| `null` | No value | everywhere |

A header field is the first field the reference names that has a value. Header
sections are the ones each format's reader names (see
[How QC works](how-qc-works.md#headers)): `version`, `well`, `curve` and
`parameter` for LAS, `binary header` and `textual header` for SEG-Y, a set type
such as `ORIGIN` for DLIS. Sections and names are matched ignoring case.

Keywords (`and`, `or`, `not`, `in`, `true`, `false`, `null`) and function names
are read ignoring case: `COALESCE(a, b)` is `coalesce(a, b)`. A dataset column
named like a keyword or a function is written in backticks: `` `in` ``,
`` `date` ``.

A hyphen outside backticks is a minus sign. `$header.ORIGIN.WELL-NAME` reads the
field `WELL` and subtracts `NAME` from it; write ``$header.ORIGIN.`WELL-NAME` ``.

## Operators

From the loosest binding to the tightest; brackets say otherwise.

| Operator | Means |
| --- | --- |
| `or` | Either condition holds. The right side is decided only when the left does not decide |
| `and` | Both conditions hold. The right side is decided only when the left does not decide |
| `not` | The condition does not hold |
| `=`, `!=`, `<`, `<=`, `>`, `>=` | Compare two values. One comparison at a time: `a > 1 and a < 5`, never `1 < a < 5` |
| `x in [a, b]`, `x not in [a, b]` | Whether a value is one of a list of at least one value |
| `&` | Join values as text: `$header.well.FLD & "-" & $header.well.WELL` |
| `+`, `-` | Add, subtract |
| `*`, `/` | Multiply, divide |
| `-x` | Negate a number |

`iif(condition, value, other)` chooses: `value` where the condition holds,
`other` where it does not, and only the branch taken is decided. There is no
`? :` and no `case`.

## How values behave

Most mistakes come from here.

- **No value.** A missing header field, a missing dataset column, blank text and
  `null` are all no value. No value is the same only as no value, so
  `$header.well.STAT != "PLUGGED"` holds for a file without a `STAT` and
  `$header.well.STAT = "PLUGGED"` does not. An ordering comparison (`<`, `>`)
  with no value is false. Arithmetic with no value gives no value, as in SQL;
  `coalesce` says what to use instead. `&` reads no value as no text, and a join
  that gives blank text is no value.
- **Text** compares ignoring case and the space around it: `$header.well.COMP =
  "acme"` holds for `" ACME "`. Ordering text compares it the same way,
  character by character.
- **Numbers** compare as numbers: `$header.well.STOP > 1000` holds for the text
  `"1500.5"`, and `$header.parameter.EKB = 25` for `"25.0"`. **Two texts that
  both read as numbers compare as numbers too**, because every value QC reads
  from a file or a dataset is text: `$header.well.STOP <= $lookup.well.TD_M`
  compares `"999"` and `"1000"` as the numbers they are. A number compared for
  equality with text that is not a number is simply not equal; the same text
  ordered against a number, or used in arithmetic, cannot be worked with (see
  [What a rule comes to](#what-a-rule-comes-to)). Arithmetic is exact on
  decimals: `12.5 * 0.3048` is `3.81`.
- **Dates.** A value `date()` makes compares as a moment (a day at midnight
  UTC), against another date or against text in ISO 8601: `date($header.well.DATE,
  '%d-%b-%Y') > "2020-01-01"`. Text that is not ISO 8601 cannot be ordered
  against a date. A date written as text and not read with `date()` is text, and
  compares as text.
- **True and false** equal `true` and `false` or the text `"true"` and `"false"`
  (ignoring case). They cannot be ordered.
- **Conditions.** A condition is true, false, or no value, which counts as false.
  A value inside `and`, `or`, `not` or `iif` that is neither (a field holding
  `"Y"`) cannot be tested: compare it (`$lookup.well.OFFSHORE = "Y"`).
- **Joining.** `&` writes a number in its shortest form (`12.50` as `12.5`),
  true or false as `true` or `false`, a day as `YYYY-MM-DD` and a moment in ISO
  8601.

A `find_by` line matches its values as text, never as numbers: a well id written
`0012` does not find the row `12`. See [Master data](master-data.md#how-a-row-is-found).

## Functions

| Function | Gives |
| --- | --- |
| `iif(condition, value, other)` | `value` where the condition holds, `other` where it does not; only the branch taken is decided |
| `coalesce(value, value, ...)` | The first value that is there: not missing and not blank. Two or more values |
| `nullif(value, other)` | No value when `value` is the same as `other`, otherwise `value`: `nullif($header.parameter.EKB, $header.well.NULL)` drops the file's null, whether it is written as a number or as text |
| `empty(value)` | True when the value is missing or blank |
| `trim(text)` | The text without the space around it |
| `upper(text)`, `lower(text)` | The text in upper case, in lower case |
| `substring(text, start, length)` | Part of the text from the character at `start`, counting from 1, `length` characters long, or to the end when `length` is left out. A start past the end gives empty text |
| `left(text, count)`, `right(text, count)` | The first or last `count` characters; `count` is a whole number, 0 or more |
| `replace(text, find, with)` | The text with every occurrence of `find`, in any case, replaced by `with`. `find` must not be empty |
| `length(text)` | How many characters the text holds |
| `contains(text, part)`, `startsWith(text, part)`, `endsWith(text, part)` | Whether the text holds, starts with or ends with `part`, in any case. False for no value |
| `number(value)` | The value as a number, text read with `.` before the decimals and an exponent allowed (`1.5e3`) |
| `text(value)` | The value as text: a number in its shortest form, true or false, a date as `YYYY-MM-DD` or in ISO 8601 |
| `round(number, digits)` | Rounded to `digits` decimals, 0 to 15 (0 when left out), halves away from zero as SQL rounds them |
| `abs(number)` | The number without its sign |
| `matches(text, 'pattern')` | True when the text matches the regular expression (Rust `regex` syntax). The pattern is written in quotes and compiled when the rules are, so a pattern that does not compile is refused then. False for no value |
| `capture(text, 'pattern', 'group')` | The part of the text a named group of the pattern matched, as `capture($file.name, '^(?P<well>[A-Z0-9-]+)_', 'well')`, or no value when the text does not match. The pattern and the group are written in quotes; a group the pattern does not name is refused |
| `date(text, 'format', ...)` | The text read as a date in the first of the `strftime` formats it matches (`'%d-%b-%Y'`, `'%Y-%m-%d'`), or in ISO 8601 when no format is given. Text that is not a date in those formats cannot be worked with. The formats are written in quotes |
| `metres(number, unit)` | A length in metres: the number times what one of the unit is in metres. The unit is spelled as files write it (`m`, `M`, `ft`, `F`, `FT`, `ftUS`, `in`, `0.1 in`, `cm`, `mm`, `km`), case ignored. No unit gives no value; a unit that is not a length QC knows cannot be worked with |

A text function given no value gives no value (`upper($header.well.WELL)` for a
file without a `WELL`). Characters are counted as a person reads them, so an
accented letter or an emoji is one character to `length`, `left`, `right` and
`substring`.

A name from another language is refused with the function this one calls it:
`isnull`, `nvl` and `ifnull` are `coalesce`; `len` and `char_length` are
`length`; `substr` and `mid` are `substring`; `ucase` and `toUpperCase` are
`upper`; `lcase` and `toLowerCase` are `lower`; `string`, `toString`, `cast`
and `convert` are `text`; `toNumber`, `parse` and `val` are `number`; `isEmpty`
and `isBlank` are `empty`; `regex`, `like`, `rlike` and `regexp` are `matches`;
`toDate`, `parseDate` and `to_date` are `date`. A near miss (`trimm`) is
answered with the function it most likely meant, `concat` with `&`, and `if`,
`case`, `when` and `choose` with `iif`.

## Conditions

`that`, `when` and `where` must be conditions: a comparison, a test (`empty`,
`contains`, `startsWith`, `endsWith`, `matches`, `in`), or a join of them with
`and`, `or` and `not`. A value is refused there:

```text
rule 'acme.x' of pack 'acme': 'that' 'upper($header.well.UWI)': it gives a value, and it is a condition: compare it, such as $header.well.UWI = $lookup.well.UWI, or test it, such as not empty($header.well.UWI)
```

A `that` or a `when` must read something of the file or of a lookup's row. One
that reads only parameters decides the same way for every file, and is refused.
A `where` must read a column of its dataset, and reads nothing of a file: it
chooses the rows once a run, before any file is checked. A value of the file is
compared in a lookup's `find_by` line instead.

## A find_by line

A `find_by` line is one or more comparisons `=`, joined by `and`, each with a
column of the dataset on its left and a value of the file on its right:

```yaml
find_by:
  - UWI = $header.well.UWI
  - UWI = upper(replace($header.well.API, " ", ""))
  - WELL_NAME = $header.well.WELL and FIELD = $header.well.FLD
  - WELL_NAME = capture($file.name, '^(?P<well>[A-Z0-9-]+)_', 'well')
```

The right side is any expression of the file. It reads no column of the
dataset, no other lookup's row, and must read something of the file. A line
compares each column once. How the lines find a row is in
[Master data](master-data.md#how-a-row-is-found).

## What a rule comes to

| The expression | An `assert` | A `when` |
| --- | --- | --- |
| holds | `pass` | the rule applies |
| does not hold (false, or no value) | `fail`, with every value it read in `observed` and the expression in `expected` | `not_applicable` |
| reads a lookup's row, and the lookup found none, or the file gives nothing to find it by | `not_applicable`: the `lookup_found` rule reports it once | `not_applicable` |
| reads a lookup's row, and the lookup found several rows | `not_evaluated` | `not_evaluated` |
| reads the header, and the header could not be read | `not_evaluated` | `not_evaluated` |
| meets a value it cannot work with (text where it computes with a number) | `not_evaluated`, naming the part of the expression and the value | `not_evaluated` |

A failed `assert` says what it read, so the reason is in the finding:

```text
observed: $header.parameter.EKB is '50.0'; $unit.parameter.EKB is 'M'; $lookup.well.KB_M is '25'
expected: abs(metres($header.parameter.EKB, $unit.parameter.EKB) - $lookup.well.KB_M) <= $param.kb_tolerance
```

A rule that should fail a file that lacks a value says so: `not
empty($header.well.UWI)` fails a file without a `UWI`. A rule that should leave
such a file alone says so in its `when`: `when: 'not empty($header.parameter.EKB)'`.

## Writing an expression in YAML

An expression is a YAML scalar first, and YAML reads some characters before the
expression language sees them.

| The expression | What YAML does | Write it |
| --- | --- | --- |
| starts with a quote: `"Run " & $header.well.RUN` | reads `"Run "` as the whole value and refuses the rest | `'"Run " & $header.well.RUN'` |
| starts with a backtick | refuses the character | quote it |
| holds `: ` | reads a mapping | quote it |
| holds ` #` | cuts the rest off as a comment | quote it |
| holds `,` inside `{ ... }` | splits the flow mapping at the comma | write the rule in block style, or quote the expression |
| is `NULL`, `null`, `~`, `true` or `false` alone | reads no value, or a boolean | quote it |

Single quotes keep the double quotes inside as they are, which is why they are
the usual choice: `that: 'abs($lookup.well.KB_M - 25) <= 0.1'`. Inside single
quotes a single quote is written twice, so the text `O'BRIEN` is written
`that: '$header.well.COMP = "O''BRIEN"'`.

## Errors when the rules are read

Each message starts with the rule and its pack, then the expression, then what
is wrong at which character:

| Written | Message |
| --- | --- |
| `a == b` | `'==' at character 3: an expression compares with a single '=', such as status = "FINAL"` |
| `a <> b` | `'<>' at character 3: an expression writes 'is not equal' as '!='` |
| `a && b`, `a \|\| b` | `joins conditions with the word and`, `... the word or, and joins text with '&'` |
| `a ?? b` | `takes the first value that is there with coalesce(a, b)` |
| `a ? b : c` | `chooses with iif(condition, value, other)` |
| `!a` | `negates a condition with the word not` |
| `trimm(a)` | `'trimm' (at character 1) is not a function of the expression language. Did you mean trim(text)?` |
| `$trim(a)` | `a function is written without '$', such as trim(text)` |
| `header.well.UWI` | `'header.' (at character 1) is written $header.: ...` |
| `$file.colour` | `is not a fact of the file; they are $file.name, $file.path, ...` |
| `$lookup.well` | `names a lookup and no column: a lookup's row is read as $lookup.<lookup>.<column>` |
| `UWI = 'x'` in a `that` | `'UWI' (at character 1) is a column of a dataset's row, and this expression reads the file` |
| `a = 1 = 2` | `chains comparisons` |
| `a in []` | `'in' looks for a value among at least one` |
| `status is FINAL` | `'is' (at character 8) is not an operator of the expression language: compare with = or != ..., and test for a value with empty(status) or not empty(status)` |
| `coalesce(a)` | `it takes at least 2 values: coalesce(value, value, ...)` |
| `iif(a, b)` | `it takes 3: iif(condition, value, other)` |
| `upper(a) and b = 1` | `the left side of 'and' is 'upper(a)', which gives text, not true or false` |
| `upper(a = 1)` | `a value given to upper is 'a = 1', a condition` |
| `a + "x"` | `'"x"' gives text, and '+' computes with numbers; join text with '&'` |
| `matches(a, p)` | `matches takes its pattern as a text written in quotes` |
| `capture(a, '^(?P<cc>x)', 'country')` | `pattern '^(?P<cc>x)' has no group named 'country'` |
| `$header.EKB > $param.nothing` | `it reads $param.nothing, which no pack declares` |
| `$lookup.bore.UWI` | `no pack declares lookup 'bore'; the lookups are ...` |
