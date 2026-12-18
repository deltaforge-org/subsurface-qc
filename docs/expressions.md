# Expressions

An expression is a small formula a rule pack writes as text. It is how a rule
says something no fixed check kind says: that the kelly bushing a file declares
agrees with the well master, that a log of an offshore well has a drill floor
elevation, that the field in the header is the field of the well the file names.

Expressions are written in seven places, and nowhere else:

| Where | What it gives | Example |
| --- | --- | --- |
| `check: { kind: assert, that: ... }` | A condition the file must meet. The rule passes when it holds and fails when it does not | `that: '$header.well.COMP = $lookup.well.OPERATOR'` |
| `check: { kind: row_assert, that: ... }` | A condition every row of a part must meet, on the row's columns | `that: 'abs(BVW - PHIE * SW) <= 0.005'` |
| `when: '...'` on a rule | A condition the file must meet for the rule to apply at all. When it does not hold the rule is `not_applicable` | `when: '$lookup.well.OFFSHORE = "Y"'` |
| `where: '...'` on a rule's check | The rows of a part the rule is held to: a condition on the row's columns | `where: 'not empty(PHIE) and DEPT > 1000'` |
| `where: '...'` on a dataset reference or a lookup | The rows of a dataset that count: a condition on the dataset's own columns | `where: 'STATUS != "PLUGGED"'` |
| `find_by:` lines of a lookup | Each line compares columns of a dataset with values of the file | `- UWI = upper(trim($header.well.UWI))` |
| `value:` of a fact of a dataset made of the delivery | What one file says for its row of the dataset ([Master data](master-data.md)) | `value: "convert(number($header.EGL), $unit.EGL, 'm')"` |

The language is small and fixed, with SQL's function names and behaviour where
SQL has them. It is the expression language of the osdu-delivery mappings,
carried over with its grammar, functions and rules. An expression is at most
2000 characters and nests at most 48 levels. It reads no random source, and the
clock only through `today()` and `now()`: a file is judged the same way every
time it and the rules are the same, but for a rule that compares with the day
it is checked.

Every expression is read when the rules are compiled, before any file is opened.
An expression that cannot be read is refused with the rule's id, where in the
expression the problem is, and what to write instead.

## What an expression reads

| Written | Reads | Allowed in |
| --- | --- | --- |
| `$header.well.UWI` | The value of a header field: its section, then its name | `that`, `when`, a rule's `where`, the right side of `find_by` |
| `$header.EKB` | The value of a header field by its name alone, in whatever section it is | `that`, `when`, a rule's `where`, `find_by` |
| `` $header.`binary header`.sample_format `` | A section or a name that holds a space or a hyphen, in backticks | `that`, `when`, a rule's `where`, `find_by` |
| `$unit.parameter.EKB` | The unit that header field declares (`F`, `M`, `GAPI`) | `that`, `when`, a rule's `where`, `find_by` |
| `$header.PARAMETER.EKB.VALUES`, `$unit.PARAMETER.EKB.VALUES` | A field of a header object, as a DLIS header is made of objects: its section (the set type), its object, then its name (the attribute label). A parameter's value is its `VALUES` attribute | `that`, `when`, a rule's `where`, `find_by` |
| `$file.name` | The file's name, without its folder | `that`, `when`, a rule's `where`, `find_by` |
| `$file.path` | The file's path as it was listed | `that`, `when`, a rule's `where`, `find_by` |
| `$file.extension` | The file's extension, lower case, with `.gz` kept (`las`, `las.gz`) | `that`, `when`, a rule's `where`, `find_by` |
| `$file.size` | The file's size in bytes, a number | `that`, `when`, a rule's `where`, `find_by` |
| `$file.format` | The format the file is read as (`las`, `segy`, `dlis`) | `that`, `when`, a rule's `where`, `find_by` |
| `$file.version` | The version of its standard the file declares (`2.0`) | `that`, `when`, a rule's `where`, `find_by` |
| `$lookup.well.KB_M` | A column of the dataset row the lookup `well` found for the file | `that`, `when`, a rule's `where` |
| `$param.kb_tolerance` | A parameter of the rule's own pack, as the run sets it | everywhere |
| `$param.las.depth_tolerance` | A parameter of another pack, by its full name | everywhere |
| `$stat.DEPT.max`, `` $stat.`$first`.min ``, `$stat.$first.last` | A statistic of a column of a part: `first`, `last`, `min`, `max`, `min_at`, `max_at`, `count`, `nulls`, `sum`, `mean` ([Statistics of a part](#statistics-of-a-part)), in an assert of the rows its `where` chooses where it gives one | an `assert`'s `that`, a fact of a dataset made of the delivery |
| `$stat.rows` | How many rows the part has, or in an assert of them its `where` chooses | an `assert`'s `that`, a fact of a dataset made of the delivery |
| `$stat.$each.min`, `` unitOf(`$each`) `` | The column an `assert` that gives `each` is judged for, once for every column its selectors choose ([Every column a selector chooses](#every-column-a-selector-chooses)) | the `that` of an `assert` that gives `each` |
| `hasColumn(RMF)`, `` hasColumn(`$quantity:resistivity`) `` | Whether the part holds a column a name or a selector means, of any number ([Whether a part holds a column](#whether-a-part-holds-a-column)) | `that`, `when`, a rule's `where`, a fact of a dataset made of the delivery |
| `STATUS`, `` `WELL NAME` `` | A column of the row being decided: of a part, in a `row_assert`'s `that` and a rule's `where` ([The rows of a part](#the-rows-of-a-part)); of a dataset, in a dataset's `where` and the left side of `find_by`. A name that holds a space, a hyphen or another character that is not a letter, a digit or `_` is written in backticks | `row_assert`'s `that`, `where`, the left side of `find_by` |
| `"FINAL"`, `'FINAL'` | Text. Escapes are `\\`, `\"`, `\'`, `\n`, `\t` and `\r` | everywhere |
| `12`, `12.5`, `1e3` | A number. Write `0.5`, not `.5`; a negative number is `-` before it | everywhere |
| `true`, `false` | True or false | everywhere |
| `null` | No value | everywhere |

A header field is the first field the reference names that has a value. Header
sections are the ones each format's reader names (see
[Headers](how-qc-works.md#headers)): `version`, `well`, `curve` and
`parameter` for LAS, `binary header` and `textual header` for SEG-Y, a set type
such as `ORIGIN` for DLIS. Sections and names are matched ignoring case.

Keywords (`and`, `or`, `not`, `in`, `true`, `false`, `null`) and function names
are read ignoring case: `COALESCE(a, b)` is `coalesce(a, b)`. A column named
like a keyword is written in backticks: `` `in` ``. A name is a function only
where `(` follows it, so a column named like a function is written as it is:
in `ln(LN) > 0`, `ln(` is the natural logarithm and `LN` the long normal curve,
and `PI`, `EXP`, `MOD` or `DATE` alone are columns (backticks, `` `date` ``,
are read the same way). Where an expression reads no column, as an `assert`'s
`that` and a `when` do, a function's name alone is refused as a call whose
brackets were left out: `today` is `today()`.

A column a `row_assert`, a `where`, `$stat` or `unitOf` reads may be written as a
selector of one column, in backticks: `` `$first` `` for a log's index,
`` `$mnemonic:INCL` `` for whichever spelling of the inclination the file writes
(`INCL`, `DEVI`, `INC`, `HDEV`). A name written plainly matches that name only.
`hasColumn` takes a selector of any number of columns:
`` hasColumn(`$quantity:pressure`) `` holds when the part holds a pressure curve.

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
| `floor(number)`, `ceil(number)` | The largest whole number not above the number, and the smallest not below it: `floor(-2.5)` is -3, `ceil(-2.5)` is -2. A decimal stays exact |
| `mod(number, divisor)` | The remainder of `number` divided by `divisor`, with the sign of `number`, as SQL's `MOD` gives it: `mod(7, 3)` is 1, `mod(-7, 3)` is -1, `mod(5.5, 2)` is 1.5. Exact on decimals. An azimuth is brought into 0 to 360 with `mod(mod(AZIM, 360) + 360, 360)`. A divisor of 0 cannot be worked with |
| `sqrt(number)` | The square root. A negative number cannot be worked with |
| `pow(number, power)` | The number raised to the power: Archie's water saturation, with a = 1 and m = n = 2, is `pow($param.rw / (pow(PHIE, 2) * RT), 0.5)`. A decimal raised to a whole power stays exact while the result fits a decimal (`pow(1.1, 2)` is 1.21, as `1.1 * 1.1` is); otherwise the result is a binary number. Zero to a negative power, and a negative number to a power that is not whole, cannot be worked with |
| `exp(number)` | e raised to the number |
| `ln(number)`, `log10(number)` | The natural logarithm, and the logarithm to base 10. A number of 0 or less cannot be worked with. A logarithm to another base is `ln(number) / ln(base)` |
| `pi()` | The number pi, 3.141592653589793 |
| `radians(degrees)`, `degrees(radians)` | An angle in degrees in radians, and an angle in radians in degrees: `radians(180)` is pi |
| `sin(radians)`, `cos(radians)`, `tan(radians)` | The sine, cosine and tangent of an angle in radians. An angle in degrees, as files write them, is converted first: `cos(radians(INCL))` |
| `asin(number)`, `acos(number)`, `atan(number)` | The angle in radians whose sine, cosine or tangent the number is. `asin` and `acos` take a number from -1 to 1; outside that cannot be worked with |
| `atan2(y, x)` | The angle in radians of the point (`x`, `y`) from the `x` axis, from -pi to pi, knowing the quadrant `atan(y / x)` cannot: `mod(degrees(atan2(EAST - previous(EAST), NORTH - previous(NORTH))) + 360, 360)` is the bearing from the row before. `atan2(0, 0)` is 0, as SQL gives it |
| `dogleg(inclination1, azimuth1, inclination2, azimuth2)` | The dogleg between two survey stations, in degrees: the angle between the well's directions at the two, each an inclination from vertical and an azimuth, in degrees, by the minimum curvature method, `cos DL = cos(I2 - I1) - sin I1 sin I2 (1 - cos(A2 - A1))`. `dogleg(10, 50, 25, 50)` is 15 and `dogleg(90, 359, 90, 1)` is 2. The dogleg severity per 30 m from the row before is at most 3 when `dogleg(previous(INCL), previous(AZIM), INCL, AZIM) * 30 <= 3 * abs(metres(MD, unitOf(MD)) - metres(previous(MD), unitOf(MD)))`, written multiplied out so a repeated station does not divide by nothing ([row_assert](check-kinds.md#row_assert) shows it on WITSML stations) |
| `least(value, value, ...)`, `greatest(value, value, ...)` | The least or the greatest of the values, ordered as `<` orders them: numbers as numbers (text that reads as a number too), dates as dates, text as text. A value that is no value is passed over; none at all gives no value. `least(number($header.well.STRT), number($header.well.STOP))` is the top of a log however it was logged |
| `digits(number)`, `decimals(number)` | How many digits the number has (its precision) and how many follow its decimal point (its scale), counted on the number as it is, so they say whether a value fits a column of that precision and scale: leading zeros, and trailing zeros after the point, are not counted (`digits('123.40')` is 4, `decimals('123.40')` is 1, `digits('0.0120')` is 3), and zero has one digit. A reading of a curve is counted the same way |
| `matches(text, 'pattern')` | True when the text matches the regular expression (Rust `regex` syntax). The pattern is written in quotes and compiled when the rules are, so a pattern that does not compile is refused then. False for no value |
| `capture(text, 'pattern', 'group')` | The part of the text a named group of the pattern matched, as `capture($file.name, '^(?P<well>[A-Z0-9-]+)_', 'well')`, or no value when the text does not match. The pattern and the group are written in quotes; a group the pattern does not name is refused |
| `date(text, 'format', ...)` | The text read as a date in the first of the `strftime` formats it matches (`'%d-%b-%Y'`, `'%Y-%m-%d'`), or in ISO 8601 when no format is given. Text that is not a date in those formats cannot be worked with. The formats are written in quotes. A format with a zone (`%z`) reads the moment in that zone, as every moment is held in UTC |
| `daysBetween(from, to)` | The days from one date or moment to another, with a fraction for the hours: `daysBetween($header.well.DATE, today())`. Negative when `to` is before `from`. No value when either is none; text that is not a date cannot be worked with |
| `hoursBetween(from, to)` | The hours from one moment to another, with a fraction for the minutes |
| `metres(number, unit)` | A length in metres: the number times what one of the unit is in metres. The unit is spelled as files write it (`m`, `M`, `ft`, `F`, `FT`, `ftUS`, `in`, `0.1 in`, `cm`, `mm`, `km`), case ignored. No unit gives no value; a unit that is not a length QC knows cannot be worked with |
| `convert(number, from, to)` | The number in unit `from`, in unit `to`: `convert($header.BHT, $unit.BHT, 'degC')`. Both units are of one dimension ([Units](#units)); a unit QC does not know, or two dimensions, cannot be worked with. No value or no unit gives no value |
| `unitSymbol(text)` | The unit's canonical symbol however a file spells it: `unitSymbol('F')` and `unitSymbol('FT')` are `ft`, `unitSymbol('G/C3')` is `g/cm3`, `unitSymbol('OHMM')` is `ohm.m`. No value for a unit QC does not know |
| `isUnit(text)` | Whether the text is a unit QC knows. False for no value |
| `unitDimension(text)` | What a unit measures (`length`, `pressure`, `temperature`, ...), or no value for a unit QC does not know |
| `geoDistance(latitude, longitude, latitude, longitude)` | The distance between two positions in metres: the geodesic on the WGS 84 ellipsoid (Karney's algorithm). Latitudes and longitudes are in degrees; no value for any gives no value |
| `projectEasting(latitude, longitude, grid)`, `projectNorthing(latitude, longitude, grid)` | Where a position falls on a map grid: any projected coordinate reference system of the EPSG dataset, named by its code (`'EPSG:23031'` or `'23031'`), so a file's latitude and longitude are held to its easting and northing, `abs(projectEasting(latitude, longitude, 'EPSG:23031') - easting) <= 1`. See [Map grids and datum shifts](#map-grids-and-datum-shifts) for the grids, the units and what cannot be worked with. Latitudes and longitudes are in degrees; no value for any argument gives no value |
| `shiftLatitude(latitude, longitude, transformation)`, `shiftLongitude(latitude, longitude, transformation)` | The latitude, or the longitude, of a position moved from one datum to another by an EPSG transformation named by its code (`'EPSG:1311'` or `'1311'`), from the transformation's source datum to its target: `abs(shiftLatitude(latitude, longitude, 'EPSG:1311') - wgs84_latitude) < 0.00001` holds an ED50 position to its WGS 84 one. Degrees in and out, the longitude given back from -180 to 180. The transformations QC applies are listed in [Map grids and datum shifts](#map-grids-and-datum-shifts); no value for any argument gives no value |
| `today()` | The day the file is checked, at midnight UTC: `date($header.well.DATE) <= today()` holds a date to the past |
| `now()` | The moment the file is checked, in UTC |
| `previous(column)` | In a `row_assert`, the column's value on the row before, in the part's order (of the rows a `where` chooses, when the rule has one): `MD > previous(MD)`, `abs(INCL - previous(INCL)) <= 1`. The first row has no row before: a row where a value it reads is no value is passed over, as `empty_values: skip` has it, so the first row is not judged. The row before is the part's row before, whatever object it belongs to: in a WITSML document of several trajectories, the first station of the second has the last of the first before it, so a rule on stations keeps to one trajectory with `trajectory_attr_uid != previous(trajectory_attr_uid) or ...`. A `where`, an `assert` and a `when` do not read it |
| `unitOf(column)` | The unit a column of the part declares, as its reader carries it (a LAS curve's `~Curve` unit, a DLIS channel's units, an AGS4 heading's `UNIT`): `unitSymbol(unitOf(GR)) = 'gAPI'`, `convert(DT, unitOf(DT), 'us/ft') < 200`. In a `row_assert` and its `where`; in an `assert` and its `where`, which are then decided with the part its `part` names; in a rule's `when`, of the part the rule reads, known from its columns before any of its rows is read (`when: 'unitSymbol(unitOf(DEPT)) = "m"'`), a rule whose part lacks the column not applying; and in a fact of a dataset made of the delivery, of the part the fact's `part` names. No value for a column that declares none |
| `hasColumn(column)` | Whether the part holds a column a name or a selector in backticks means, of any number: `hasColumn(RMF)`, `` hasColumn(`$quantity:resistivity`) ``, `` hasColumn(`$match:^AQAP`) ``. True or false, so it is a condition of its own: `when: 'hasColumn(`$quantity:resistivity`)'`. Known from the part's columns before any of its rows is read, so a `when` asks it, of the part the rule reads (the check's `part`, or the format's default part), as do an `assert`, a `row_assert`, a rule's `where` and a fact of a dataset made of the delivery ([Whether a part holds a column](#whether-a-part-holds-a-column)) |

A text function given no value gives no value (`upper($header.well.WELL)` for a
file without a `WELL`). Characters are counted as a person reads them, so an
accented letter or an emoji is one character to `length`, `left`, `right` and
`substring`.

A function of numbers given no value gives no value too, as arithmetic does:
`sqrt($header.parameter.BHT)` for a file without a `BHT`, and `dogleg` when any
of its four angles is missing. `sqrt`, `exp`, `ln`, `log10`, `pi`, `radians`,
`degrees`, the trigonometric functions, `atan2` and `dogleg` give binary
numbers, good to about 15 significant digits, so their results are compared
within a tolerance: `abs(sin(radians(30)) - 0.5) < 0.000001`, never
`sin(radians(30)) = 0.5`. What they cannot compute (the square root of a
negative number, the logarithm of 0 or less, `asin` or `acos` of a number
outside -1 to 1, `mod` by 0, a result too large to hold) cannot be worked with,
and the finding says which value it was (see
[What a rule comes to](#what-a-rule-comes-to)).

A name from another language is refused with the function this one calls it:
`isnull`, `nvl` and `ifnull` are `coalesce`; `len` and `char_length` are
`length`; `substr` and `mid` are `substring`; `ucase` and `toUpperCase` are
`upper`; `lcase` and `toLowerCase` are `lower`; `string`, `toString` and `cast`
are `text`; `toNumber`, `parse` and `val` are `number`; `isEmpty` and `isBlank`
are `empty`; `regex`, `like`, `rlike` and `regexp` are `matches`; `toDate`,
`parseDate` and `to_date` are `date`; `ceiling` is `ceil`; `fmod`, `modulo` and
`remainder` are `mod`; `power` is `pow`; `arcsin`, `arccos`, `arctan` and
`arctan2` are `asin`, `acos`, `atan` and `atan2`; `toRadians` and `deg2rad` are
`radians`; `toDegrees` and `rad2deg` are `degrees`. A near miss (`trimm`) is
answered with the function it most likely meant, `concat` with `&`, `if`,
`case`, `when` and `choose` with `iif`, `log` with `ln` and `log10` (SQL
dialects disagree on which `log` is), `%` with `mod` and `^` with `pow`.

## Units

`metres`, `convert`, `unitSymbol`, `isUnit` and `unitDimension` know the units below,
by dimension. A unit is matched with case ignored, the space around it and any
brackets round it (`[m]`) dropped: `F`, `FT` and `ft` are one unit. A spelling
means one unit only, so where files use one spelling for two units the one the
formats QC reads mean is kept: `F` is the foot (a temperature in Fahrenheit is
`DEGF`), `d` is a day, `md` is a millidarcy, `s/m` is a slowness (a
conductivity in siemens per metre is `siemens/m`). A value converts only
between units of one dimension.

| Dimension | Units (canonical symbol, then other spellings) |
| --- | --- |
| length | `m` (`meter`, `meters`, `metre`, `metres`, `м`); `cm` (`centimeter`, `centimeters`, `centimetre`, `centimetres`, `см`); `mm` (`millimeter`, `millimeters`, `millimetre`, `millimetres`, `мм`); `km` (`kilometer`, `kilometers`, `kilometre`, `kilometres`, `км`); `ft` (`f`, `feet`, `foot`); `ftUS` (`usft`, `us-ft`, `us ft`, `sft`, `us survey foot`, `us survey feet`); `in` (`inch`, `inches`); `0.1 in` (`.1in`, `0.1in`); `yd` (`yard`, `yards`); `mi` (`mile`, `miles`) |
| area | `m2` (`m^2`, `sq m`, `sqm`); `km2` (`km^2`, `sq km`); `ft2` (`ft^2`, `sq ft`, `sqft`); `in2` (`in^2`, `sq in`); `acre` (`acres`, `ac`); `ha` (`hectare`, `hectares`) |
| volume | `m3` (`m^3`, `cu m`, `sm3`); `L` (`liter`, `liters`, `litre`, `litres`); `cm3` (`cm^3`, `cc`, `c3`); `mL` (`ml`, `millilitre`, `millilitres`, `milliliter`, `milliliters`); `ft3` (`ft^3`, `cu ft`, `cf`, `scf`); `Mcf` (`mscf`); `MMcf` (`mmscf`); `bbl` (`bbls`, `stb`, `rb`); `galUS` (`gal`, `usgal`, `us gal`) |
| time | `s` (`sec`, `secs`, `second`, `seconds`); `ms` (`msec`, `millisecond`, `milliseconds`); `us` (`usec`, `µs`, `μs`, `microsecond`, `microseconds`); `min` (`mn`, `minute`, `minutes`); `h` (`hr`, `hrs`, `hour`, `hours`); `d` (`day`, `days`); `yr` (`yrs`, `year`, `years`) |
| mass | `kg` (`kilogram`, `kilograms`); `g` (`gram`, `grams`); `lbm` (`lb`, `lbs`, `pound`, `pounds`); `t` (`tonne`, `tonnes`) |
| temperature | `K` (`degk`, `kelvin`); `degC` (`deg c`, `°c`, `ºc`, `celsius`, `cel`); `degF` (`deg f`, `°f`, `ºf`, `fahrenheit`); `degR` (`deg r`, `°r`, `rankine`) |
| pressure | `Pa` (`pascal`, `pascals`); `kPa` (`kpaa`, `kpag`); `MPa`; `bar` (`bars`); `mbar`; `psi` (`psia`, `psig`, `lbf/in2`); `atm`; `kgf/cm2` (`ksc`) |
| density | `kg/m3` (`kg/m^3`, `k/m3`); `g/cm3` (`g/cc`, `g/c3`, `gm/cc`, `g/cm^3`, `gr/cc`); `lbm/galUS` (`lbm/gal`, `lb/gal`, `lb/g`, `ppg`); `lbm/ft3` (`lb/ft3`, `pcf`); `mg/L`; `g/L` |
| velocity | `m/s` (`mps`); `km/s`; `ft/s` (`f/s`, `fps`); `m/h` (`m/hr`); `ft/h` (`ft/hr`, `f/hr`, `fph`); `m/min`; `ft/min` |
| slowness | `s/m`; `us/m` (`usec/m`, `µs/m`, `μs/m`); `us/ft` (`us/f`, `usec/ft`, `usec/f`, `µs/ft`, `μs/ft`) |
| angle | `rad` (`radian`, `radians`); `deg` (`dega`, `degree`, `degrees`, `°`, `º`, `degree (supplier to define representation)`); `mrad`; `grad` (`grads`, `gon`, `gradian`, `gradians`); `arcmin` (`arc-minute`, `arc-minutes`, `arc minute`, `arc minutes`); `arcsec` (`arc-second`, `arc-seconds`, `arc second`, `arc seconds`) |
| dogleg severity | `rad/m`; `deg/100ft` (`deg/100f`, `°/100ft`, `dega/100ft`); `deg/30m` (`°/30m`, `dega/30m`); `deg/10m` (`°/10m`) |
| frequency | `Hz` (`hertz`); `kHz`; `rpm` (`rev/min`, `r/min`); `spm` (`strokes/min`, `stk/min`) |
| ratio | `1` (`fraction`, `frac`, `dec`, `decimal`, `v/v`, `m3/m3`, `unitless`, `unity`); `%` (`pct`, `percent`, `pu`, `p.u.`); `ppm` (`parts per million`); `ppb` |
| resistivity | `ohm.m` (`ohmm`, `ohm-m`, `ohm m`, `ohms.m`, `ohm·m`) |
| conductivity | `siemens/m`; `mS/m` (`mmho/m`, `mmhos/m`, `msiemens/m`) |
| gamma ray | `gAPI` (`api`, `api units`) |
| flow rate | `m3/s`; `m3/h` (`m3/hr`); `m3/d` (`m3/day`, `sm3/d`); `bbl/d` (`bbl/day`, `bpd`, `bopd`, `bwpd`, `stb/d`, `b/d`); `ft3/d` (`scf/d`); `Mcf/d` (`mscf/d`, `mcfd`); `L/min` (`lpm`); `galUS/min` (`gal/min`, `gpm`) |
| permeability | `darcy` (`darcies`); `mD` (`millidarcy`, `millidarcies`) |
| viscosity | `Pa.s` (`pa s`); `cP` (`centipoise`, `mpa.s`) |
| electric potential | `V` (`volt`, `volts`); `mV` (`millivolt`, `millivolts`) |
| force | `N` (`newton`, `newtons`); `kN`; `lbf`; `klbf` (`klb`, `kip`, `kips`) |
| shot density | `shots/m` (`shot/m`); `shots/ft` (`shots/f`, `shot/ft`, `spf`) |
| electric current | `A` (`a`, `amp`, `amps`, `ampere`, `amperes`) |

Pounds per square inch gauge and absolute (`psig`, `psia`) are one unit: which
a pressure is, the unit does not change. A standard cubic foot or metre
(`scf`, `sm3`) is a volume at stated conditions.

## Map grids and datum shifts

`projectEasting` and `projectNorthing` project onto any projected coordinate
reference system of the EPSG dataset, by its EPSG code: UTM zones on any datum
(WGS 84 `32601` to `32660` and `32701` to `32760`, ED50 `23028` to `23038`,
ETRS89 `25828` to `25838`, NAD27 `26701` to `26722`, NAD83 `26901` to `26923`,
GDA2020 MGA `7849` to `7859`), national grids (the British National Grid
`27700`, Irish Transverse Mercator `2157`, Lambert-93 `2154`, RD New `28992`),
US State Plane zones in metres and in feet, polar stereographic grids (`3031`,
`32661`) and the rest. Each is projected as PROJ projects it, from the PROJ
definition QC carries for the code, to well under a millimetre. For all but a
few dozen codes that definition is the EPSG dataset's current one; for some
old grids on the Clarke 1880 ellipsoid it puts a point a few centimetres from
where the current dataset does, and for a handful (NAD27 / Michigan North
`6200`, the NSIDC EASE grids `3973` and `3974`, RSO Malaya in chains `3167`)
further.

- **The latitude and longitude are on the grid's own datum**, as a P1/90 or
  P6/11 file writes a position's latitude, longitude, easting and northing on
  one datum. No datum is shifted: the grid's link to WGS 84 is never applied.
  To hold a WGS 84 position to an ED50 grid, shift it first.
- **The longitude is east of Greenwich**, also on a grid whose datum counts it
  from another meridian, such as NTF (Paris) / Lambert zone II, `27572`.
- **The easting and northing are in the grid's own unit**, as its files write
  them: metres, or US survey feet on a State Plane zone in feet (NAD27 / Texas
  South Central, `32040`, gives US survey feet).
- **The easting grows east and the northing north**, whatever the order and
  direction of the grid's axes. A grid whose axes point west and south (the
  South African Lo grids, `2046` to `2055`) gives the negatives of the westing
  and southing its files write.

These cannot be worked with: a code that is not a coordinate reference system
QC knows, a geographic system (`4326`) or a geocentric one (`4978`) in place of
a map grid, and a point the projection cannot take, such as a pole on a
Mercator grid (`3857`) or the opposite pole on a polar one.

`shiftLatitude` and `shiftLongitude` move a position from one datum to another
by an EPSG transformation, applied from its source datum to its target, as
PROJ applies it with that transformation chosen. QC applies the
transformations below, which EPSG gives by their parameters for the North Sea
and Norway, the United Kingdom, the US Gulf of Mexico and onshore, and
Australia. A position outside the area EPSG gives a transformation for cannot
be worked with. Transformations by a grid of shifts (NADCON and NADCON5
between NAD27 and NAD83, the US state HARN grids between NAD83 and WGS 84,
the Ordnance Survey's OSTN02 and OSTN15, the GDA94 NTv2 grid) need their grid
files and cannot be worked with; naming one says so, and a code not in the
table is answered with the list of those that are.

| Code | Name | From | To | Method | Area |
| --- | --- | --- | --- | --- | --- |
| `1133` | ED50 to WGS 84 (1) | ED50 | WGS 84 | Geocentric translations | Europe - west (DMA ED50 mean) |
| `1138` | ED50 to WGS 84 (6) | ED50 | WGS 84 | Geocentric translations | Europe - British Isles and Channel Islands onshore |
| `1139` | ED50 to WGS 84 (7) | ED50 | WGS 84 | Geocentric translations | Europe - Finland and Norway - onshore |
| `1311` | ED50 to WGS 84 (18) | ED50 | WGS 84 | Position vector (7 parameters) | Europe - common offshore |
| `1612` | ED50 to WGS 84 (23) | ED50 | WGS 84 | Position vector (7 parameters) | Norway - offshore north of 62°N; Svalbard |
| `1613` | ED50 to WGS 84 (24) | ED50 | WGS 84 | Position vector (7 parameters) | Norway - North Sea - offshore south of 62°N |
| `1998` | ED50 to WGS 84 (36) | ED50 | WGS 84 | Position vector (7 parameters) | Germany - offshore North Sea |
| `3904` | ED50 to WGS 84 (32) | ED50 | WGS 84 | Position vector (7 parameters) | Netherlands - offshore |
| `1588` | ED50 to ETRS89 (1) | ED50 | ETRS89 | Position vector (7 parameters) | Norway - offshore north of 65°N; Svalbard |
| `9224` | ED50 to ETRS89 (15) | ED50 | ETRS89 | Position vector (7 parameters) | Europe - offshore North Sea - Germany and Netherlands east of 5°E |
| `1149` | ETRS89 to WGS 84 (1) | ETRS89 | WGS 84 | Geocentric translations | Europe - ETRF by country |
| `1195` | OSGB36 to WGS 84 (1) | OSGB36 | WGS 84 | Geocentric translations | UK - Great Britain onshore and nearshore; Isle of Man |
| `1196` | OSGB36 to WGS 84 (2) | OSGB36 | WGS 84 | Geocentric translations | UK - England |
| `1197` | OSGB36 to WGS 84 (3) | OSGB36 | WGS 84 | Geocentric translations | UK - England and Wales, Isle of Man |
| `1198` | OSGB36 to WGS 84 (4) | OSGB36 | WGS 84 | Geocentric translations | UK - Scotland |
| `1199` | OSGB36 to WGS 84 (5) | OSGB36 | WGS 84 | Geocentric translations | UK - Wales |
| `1314` | OSGB36 to WGS 84 (6) | OSGB36 | WGS 84 | Position vector (7 parameters) | UK - Great Britain onshore and nearshore; Isle of Man |
| `5622` | OSGB36 to WGS 84 (8) | OSGB36 | WGS 84 | Geocentric translations | UK - Wytch Farm |
| `1315` | OSGB36 to ED50 (1) | OSGB36 | ED50 | Position vector (7 parameters) | UK - Great Britain onshore and nearshore; Isle of Man |
| `1173` | NAD27 to WGS 84 (4) | NAD27 | WGS 84 | Geocentric translations | USA - CONUS - onshore |
| `1174` | NAD27 to WGS 84 (5) | NAD27 | WGS 84 | Geocentric translations | USA - CONUS east of Mississippi River - onshore |
| `1175` | NAD27 to WGS 84 (6) | NAD27 | WGS 84 | Geocentric translations | USA - CONUS west of Mississippi River - onshore |
| `1176` | NAD27 to WGS 84 (7) | NAD27 | WGS 84 | Geocentric translations | USA - Alaska mainland |
| `15852` | NAD27 to WGS 84 (80) | NAD27 | WGS 84 | Geocentric translations | USA - GoM - east of 87.25°W |
| `15853` | NAD27 to WGS 84 (81) | NAD27 | WGS 84 | Geocentric translations | USA - GoM - 95°W to 87.25°W |
| `15854` | NAD27 to WGS 84 (82) | NAD27 | WGS 84 | Geocentric translations | USA - GoM - west of 95°W |
| `15856` | NAD27 to WGS 84 (84) | NAD27 | WGS 84 | Geocentric translations | USA - GoM OCS |
| `1188` | NAD83 to WGS 84 (1) | NAD83 | WGS 84 | Geocentric translations | North America - Canada and USA (CONUS, Alaska mainland) |
| `1150` | GDA94 to WGS 84 (1) | GDA94 | WGS 84 | Geocentric translations | Australia - GDA |
| `9688` | GDA94 to WGS 84 (2) | GDA94 | WGS 84 | Coordinate frame (7 parameters) | Australia - GDA |

## Conditions

`that`, `when` and `where` must be conditions: a comparison, a test (`empty`,
`contains`, `startsWith`, `endsWith`, `matches`, `hasColumn`, `in`), or a join
of them with `and`, `or` and `not`. A value is refused there:

```text
rule 'acme.x' of pack 'acme': 'that' 'upper($header.well.UWI)': it gives a value, and it is a condition: compare it, such as $header.well.UWI = $lookup.well.UWI, or test it, such as not empty($header.well.UWI)
```

An `assert`'s `that` or a `when` must read something of the file or of a
lookup's row. One that reads only parameters decides the same way for every
file, and is refused. A bare name there is refused too: a column of a row is
read by a `row_assert` or a rule's `where`.

A `row_assert`'s `that` and a rule's `where` must read a column of the row. One
that reads only the file decides the same way for every row of a file, and is
refused: a condition on the file is the rule's `when`, or an `assert`.

A dataset's `where` must read a column of its dataset, and reads nothing of a
file: it chooses the rows once a run, before any file is checked. A value of
the file is compared in a lookup's `find_by` line instead.

## The rows of a part

In a `row_assert`'s `that` and in a rule's `where`, a bare name is a column of
the part the rule reads, matched as a rule names columns: ignoring case, or by
the name the file wrote. Each row is decided on its own values. A numeric column
is read as a number and any other as text, so `GR > 150` compares numbers and
`ZONE = "Brent"` compares text. A value that is null, not a number or infinite,
and a text that is only space, is no value.

What the expression reads of the file (`$header`, `$unit`, `$file`, `$lookup`)
is read once for the file, before its rows are, and `$param` once for the run.
So a row can be held to its header, its lookup row or a parameter at no cost a
row:

```yaml
- id: acme.depth.within_header
  title: Every depth is within the interval the header declares
  severity: error
  category: data
  dimension: consistency
  check:
    kind: row_assert
    that: 'DEPT >= $header.well.STRT - $param.las.depth_tolerance and DEPT <= $header.well.STOP + $param.las.depth_tolerance'

- id: acme.saturation.where_porous
  title: Water saturation is between 0 and 1 where the rock has porosity
  severity: warning
  category: data
  dimension: accuracy
  check:
    kind: value_range
    columns: [SW]
    min: 0
    max: 1
    where: 'PHIE > 0.05'
```

A column that holds a list on each row (the samples of a trace) is not read by
an expression: the kinds on values judge a list item by item (see
[Check kinds](check-kinds.md#columns-columns-column-left-right)). A column the
part does not have makes the rule `not_applicable`.

A `row_assert` passes over a row where a column its condition reads has no
value, as every rule on values does, unless it says `empty_values: judge`; then
a condition such as `not empty(SW) or empty(PHIE)` is decided on every row. A
rule's `where` decides every row: a comparison with no value does not hold, so
`DEPT > 1000` does not choose a row without a depth.

## Statistics of a part

An `assert` may read what a part's rows hold, as a whole, beside what it reads
of the file. This is how a header is held to the data it describes: the depth
it says the log stops at, the count of samples it declares, the range a curve
is said to have.

| Written | Gives |
| --- | --- |
| `$stat.<column>.first`, `.last` | The column's first and last value, in the part's order |
| `$stat.<column>.min`, `.max` | Its smallest and largest number |
| `$stat.<column>.min_at`, `.max_at` | The part's index (its first column: a log's depth or time) on the row where the column's smallest, or largest, number was first read: as the index is written, a number or a text such as a time |
| `$stat.<column>.count`, `.nulls` | How many of its rows have a value, and how many have none |
| `$stat.<column>.sum`, `.mean` | The sum and the mean of its numbers |
| `$stat.rows` | How many rows the part has, or of them the `where` chooses |

The column is a name, a name in backticks, a selector that means one
column: `$first`, `` `$quantity:<name>` ``, `` `$match:<pattern>` ``, or in an
assert that gives `each`, `$each`. A value
that is null, a number that is not a number and text that is only space are no
value, as every rule on values has them; `min`, `max`, `sum` and `mean` are of
a column of numbers, and give no value when the column has none. The part is
the one the format reads by default, or the one the check's `part` names.

```yaml
- id: acme.log.stop_matches_logger_td
  title: The log goes no deeper than the logger's total depth
  check:
    kind: assert
    that: 'metres($stat.$first.max, $unit.curve.DEPT) <= metres(number($header.parameter.TDL), $unit.parameter.TDL)'
- id: acme.log.gamma_varies
  title: The gamma ray is not one value from top to bottom
  check: { kind: assert, that: '$stat.GR.min < $stat.GR.max' }
```

With a `where`, the statistics are of the rows it chooses rather than of the
whole part, the rows chosen as every rule's `where` chooses them
([The rows of a part](#the-rows-of-a-part)):

```yaml
- id: acme.log.gamma_in_the_reservoir
  title: The gamma ray in the reservoir interval is on average below 150
  check:
    kind: assert
    that: '$stat.rows = 0 or $stat.GR.mean <= 150'
    where: 'DEPT >= $param.reservoir_top and DEPT <= $param.reservoir_base'
```

A `where` that chooses no row gives the statistics of no rows, as a part with
no rows does: `$stat.rows`, `count` and `nulls` are 0, and `first`, `last`,
`min`, `max`, `sum` and `mean` have no value, so a comparison with one of them
does not hold; the rule above passes then because it says so with
`$stat.rows = 0 or`. A row the `where` cannot be decided on is not chosen, and
the rule is `not_evaluated`, counting such rows. An `assert` that reads no
`$stat` has no rows to choose, and a `where` on it is refused.

Such an assert is decided once the part has been read, in the one pass that
decides the part's other rules: reading statistics costs no second pass. A
`when`, a `row_assert`, a rule's or a dataset's `where`, a `find_by` line and
the key of a dataset made of the delivery are decided before the part is read,
so they read no statistic, and one that writes `$stat` is refused when the
rules are compiled. A column the part does not have makes the rule
`not_applicable`; a selector that means several columns, or a part that cannot
be read to its end, makes it `not_evaluated`.

A fact of a dataset made of the delivery reads them too, of each file of the
run, so a rule on one file can be held to what the other files of its well
read: the deepest reading of every log of the well, kept as the greatest
across them ([A fact over a file's data](master-data.md#a-fact-over-a-files-data)).
A fact the part cannot give (a column it does not have, a part the file does
not hold or cannot read to its end) is no value for that file.

`min_at` and `max_at` say where along the index a curve's extremes are: the
depth of its least and greatest reading, or the time of a gauge's least and
greatest pressure. A reading equal to the least or the greatest read before
is not a new one, so it is the first row with the extreme whose index is
kept. Each costs one value a column, however many rows the part has. An order
of extremes holds only for the records it describes: a buildup record reads
its lowest pressure, at the end of the drawdown, before its highest, while a
whole pretest record starts at hydrostatic pressure, its highest. For a
business that keeps its buildup records apart:

```yaml
- id: acme.buildup.extremes_in_order
  title: A buildup record reads its lowest pressure before its highest
  check: { kind: assert, that: '$stat.AQAP.min_at < $stat.AQAP.max_at' }
```

### Every column a selector chooses

An `assert` that gives `each` is judged once for every column its selectors
choose, the column written in `that` as `$each`: `$stat.$each.<statistic>`, or
`` unitOf(`$each`) ``. It fails once for every column the condition does not
hold for, or cannot be decided for, and the finding names each such column
with what was read of it, as `flat: $stat.flat.min is 0; $stat.flat.max is 0`.
A column the condition cannot be read of (a statistic of numbers of a column of
text, a list on each row) is not judged; when none of the chosen columns can
be, or the selectors choose none, the rule is `not_applicable`. Each column's
statistics are kept once, in the one pass over the part, however many
columns and rules read them.

```yaml
- id: acme.log.curves_vary
  title: Every curve's least reading is below its greatest
  check:
    kind: assert
    that: '$stat.$each.min < $stat.$each.max'
    each: $numeric_except_first
- id: acme.log.resistivity_units
  title: Every resistivity curve is in ohm metres
  check:
    kind: assert
    that: "unitSymbol(unitOf(`$each`)) = 'ohm.m'"
    each: ['$quantity:resistivity']
```

`$each` is read only by such an assert; anywhere else it is refused when the
rules are compiled.

### Whether a part holds a column

`hasColumn(column)` is true when the part holds a column a name or a selector
means, of any number, and false otherwise; a part the file does not hold holds
no column. It is known from the part's columns, before any row is read, so a
`when` asks it of the part the rule reads: a header rule that applies only to a
log with a resistivity curve, or a rule on a gauge's curves that applies only
where it has one.

```yaml
- id: acme.parameter.mud_filtrate_resistivity
  title: A log with a resistivity curve gives the mud filtrate resistivity
  when: 'hasColumn(`$quantity:resistivity`)'
  check: { kind: header_field_present, fields: [{ section: parameter, name: RMF }] }
```

A `when` that asks it reads the part's columns before the rules are decided,
and the pass over the part's rows, where there is one, reads them no second
time. Columns that cannot be read make the rule `not_evaluated`.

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

| The expression | An `assert` | A `when` | A `row_assert`, on a row | A rule's `where`, on a row |
| --- | --- | --- | --- | --- |
| holds | `pass` | the rule applies | the row passes | the row is chosen |
| does not hold (false, or no value) | `fail`, with every value it read in `observed` and the expression in `expected` | `not_applicable` | the row fails, its finding quoting the columns it read | the row is not chosen |
| reads a lookup's row, and the lookup found none, or the file gives nothing to find it by | `not_applicable`: the `lookup_found` rule reports it once | `not_applicable` | the rule is `not_applicable` | the rule is `not_applicable` |
| reads a lookup's row, and the lookup found several rows | `not_evaluated` | `not_evaluated` | the rule is `not_evaluated` | the rule is `not_evaluated` |
| reads the header, and the header could not be read | `not_evaluated` | `not_evaluated` | the rule is `not_evaluated` | the rule is `not_evaluated` |
| meets a value it cannot work with (text where it computes with a number, a division by zero, the square root of a negative number, the logarithm of 0) | `not_evaluated`, naming the part of the expression and the value | `not_evaluated` | the row fails, saying why | the rule is `not_evaluated`, counting such rows, since the rows it is held to are not known |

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
| `a % 2` | `'%' at character 3: an expression takes the remainder of a division with mod(number, divisor)` |
| `a ^ 2` | `'^' at character 3: an expression raises a number to a power with pow(number, power)` |
| `log(a)` | `'log' (at character 1): an expression takes the natural logarithm with ln(number), the logarithm to base 10 with log10(number), and one to another base as ln(number) / ln(base)` |
| `today` in a `when` | `'today' (at character 1) is a function, called as today()` |
| `trimm(a)` | `'trimm' (at character 1) is not a function of the expression language. Did you mean trim(text)?` |
| `$trim(a)` | `a function is written without '$', such as trim(text)` |
| `header.well.UWI` | `'header.' (at character 1) is written $header.: ...` |
| `$file.colour` | `is not a fact of the file; they are $file.name, $file.path, ...` |
| `$lookup.well` | `names a lookup and no column: a lookup's row is read as $lookup.<lookup>.<column>` |
| `UWI = 'x'` in a `that` | `'UWI' (at character 1) is a column of a row, which a row_assert, a rule's where and a dataset's where read, and this expression reads the file` |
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
