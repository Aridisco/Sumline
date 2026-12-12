# Sumline syntax

Every line is evaluated on its own, top to bottom. Results appear in the right column; lines that aren't calculations stay plain text.

## Text, labels and comments

| Write | Meaning |
|---|---|
| `# Trip budget` | Heading, never calculated |
| `// note` or `2 + 2 // note` | Comment; text after `//` is ignored |
| `"quoted words"` | Ignored inside a calculation |
| `Price: $10` | Label: everything before `: ` is ignored (a space after the colon is required, so `2:30` stays a time) |
| `Groceries` | A line of plain words is text, not an error |

## Arithmetic

`+ - * / ^ mod ( )`, also as words: `plus`, `and`, `with`, `minus`, `without`, `subtract`, `times`, `mul`, `multiplied by`, `divide`, `divide by`, `divided by`.

- `^` binds tighter than unary minus and is right-associative: `-2^2 = -4`, `2^3^2 = 512`.
- Numbers: `.` is the decimal point; `,` is a thousands separator in 3-digit groups (`1,000`), otherwise a decimal comma (`3,5`). A space also groups thousands: `5 300`, `1 000 000`.
- Bases: write `0b110111011`, `0o1435343` or `0x1F` for binary, octal and hex. Show a result in another base with `in bin`/`binary`, `in oct`/`octal`, `in hex`/`hexadecimal` (fractions work too: `1.5 in hex` = `0x1.8`), or in scientific notation with `in sci`/`scientific` (`5 300 in sci` = `5.3 × 10³`): `0o1435343 in hex`.
- Scales: `5k`, `2M` (capital M is a million; `2m` is metres), `3 thousand`, `million`, `billion`/`bn`, `trillion`.
- Constants: `pi`, `e`.

## Bitwise

`&` (and), `|` (or), `xor`, `<<`, `>>` work on whole numbers that fit in 64 bits: `0xF0 | 0x0F in hex` = `0xFF`, `1 << 4` = 16. `xor` is a word because `^` is the power. They bind looser than `+ -`, as in C (shifts, then `&`, then `xor`, then `|`), so `1 << 2 + 1` = 8. Fractions or units give an error.

## Variables

```
People = 2
Hotel = 140 EUR
Hotel * People
```

Names start with a letter or `_` and can't contain spaces (use `per_person`, not `per person`). Names are case-insensitive. If an assignment fails, lines that use that variable say which line to fix. Constants, units, functions and keywords (`pi`, `e`, `m`, `kg`, `sqrt`, `today`, `in`, …) can't be variable names.

## Percentages

| Write | Result |
|---|---|
| `Discount = 10%` then `200 EUR - Discount` | 180 EUR |
| `200 + 10%` | 220 |
| `20% of 30 cm` | 6 cm |
| `10% off $99.99` / `10% on 50` | 89.99 USD / 55 |
| `20% of what is 30 cm` | 150 cm |

## Blocks

A blank line starts a new block. `sum` / `total`, `avg` / `average` work on the block above; `prev` is the previous result; `sum in USD - 4%` converts and discounts the total.

`subtotal` adds up the lines since the last `#` heading or the last `subtotal`, whatever blank lines lie between. `total` then adds up the subtotals above it; with no subtotal above, `total` is the same as `sum`.

```
# Food
Groceries: 120 EUR
Restaurant: 45 EUR
subtotal                  // 165 EUR

# Travel
Train: 60 EUR
subtotal                  // 60 EUR

total                     // 225 EUR
```

`sum` only sees the block since the last blank line and doesn't count subtotal lines; `subtotal` follows headings instead of blank lines.

## Units and conversion

Convert with `in`: `4 cm in inches`, `100 °C in °F`, `2 GB in MB`.

Use `/` to write a rate per unit, such as `0.08 EUR/km`, `12 EUR/h` or `1.9 EUR/L`. Multiplying by the matching quantity cancels the denominator. For example, `450 km * 0.08 EUR/km` gives `36 EUR`.

SI prefixes `n`, `µ`, `m`, `k`, `M`, `G`, `T` (or the words `nano` … `tera`, as in `nanometres`) work in front of m, g, l, s, and `bit`/`B` (k to T only). Case matters for symbols: `5 Mm` is megametres, `5 mm` millimetres, `Ms` megaseconds, `ms` milliseconds. A prefix counts only in front of a unit, so `2M` stays two million.

Pixels convert to physical lengths through the screen density in Settings (96 ppi by default): `96 px in in` = 1 in.

| Family | Units |
|---|---|
| Length | nm, µm, mm, cm, m, km, Mm, Gm, Tm, in, ft, yd, mi |
| Mass | ng, µg, mg, g, kg, Mg, Gg, Tg, tonne, oz, lb |
| Volume | nL, µL, ml, l, kL, ML, GL, TL, tsp, tbsp, cup, pint, fl oz, gal (US) |
| Time | ns, µs, ms, s, ks, Ms, Gs, Ts, min, h, day, week, month (1/12 year), year (365 days) |
| Data | `b`/`bit` is a bit, `B` a byte: kb, Mb, Gb, Tb (also `kbit`, `Mbit`…) and KB, MB, GB, TB are decimal; KiB, MiB, GiB, TiB are binary (1024) |
| Screen | px, pt, em (1 em = 16 px, set in Settings) |
| Area | cm², m², km², ft², ha, acre (`m2`, `sqm`, `sqft` also work) |
| Angle | °, deg, rad |
| Temperature | °C, °F, kelvin (`celsius`, `fahrenheit`) |
| Currency | Every ECB currency: USD, EUR, GBP, JPY, CHF, CAD, AUD, CNY, SEK, NOK, DKK, PLN, CZK, HUF, RON, ISK, TRY, ILS, INR, IDR, MYR, PHP, THB, BRL, MXN, HKD, SGD, KRW, NZD, ZAR, plus BGN at its fixed euro rate (1.95583). Symbols before or after the amount: `$` `€` `£` `¥` `₹` `₩` `₺` `₪` `฿` `₱`. Names: `dollars`, `euro`, `sterling`, `yen`, `yuan`, `rupees`, `won`, `lira`, `shekels`, `baht`, `zloty`/`zł`, `forint`, `koruna`, `leu`, `lev`, `ringgit`, `rupiah`, `rand`, `francs` (`pounds` is the weight; the currency is `GBP`, `£` or `sterling`) |

Currency conversions use the European Central Bank's daily reference rates. When the rates are offline or older than four days, the result shows `≈` and the tooltip says where the rates came from.

## Crypto

`BTC`, `ETH`, `USDT`, `BNB`, `XRP`, `SOL`, `ADA`, `DOGE`, `LTC`, `USDC` (also `₿`, `bitcoin`, `ether`, `dogecoin`, …) convert like currencies, through EUR: `1 BTC in USD` uses the CoinGecko price in EUR and the ECB's EUR→USD rate. Prices are fetched only while a note names a coin, at most every 5 minutes. Prices older than an hour show `≈`; older than a day, or never fetched (offline), the line says no rate is available, never a made-up price.

## Functions

`sqrt`, `cbrt`, `abs`, `round`, `ceil`, `floor`, `log` (base 10), `ln`, `sin`, `cos`, `tan` (radians, or degrees with `°`/`deg`), `asin`, `acos`, `atan` (result in rad), `sinh`, `cosh`, `tanh`, `fact`. Parentheses are optional: `sqrt 16`, `sin 30°`. `root(3, 27)` = 3 takes the degree first (`root 16` alone is a square root); the comma needs a space after it, since `3,5` is a decimal comma.

### Your own functions

```
area(w, h) = w * h
area(3 m, 4 m)            // 12 m²
```

A definition line works below it in the same note and shows no result. Functions take any number of arguments (a space after each comma), can use variables defined above the call, and can call other functions, but not themselves. For functions every note can use, add one definition per line in Settings › General › Functions; a note's own definition with the same name wins. Like variables, a function can't take the name of a constant, unit or built-in function.

## Dates and times

| Write | Result |
|---|---|
| `today`, `tomorrow`, `yesterday` | A date |
| `today + 2 weeks`, `today - 3 days`, `tomorrow + 1 month`, `next friday + 1 week` | Whole numbers of days, weeks, months or years |
| `fromunix 1700000000` | A Unix timestamp as a local date and time |
| `2:30 pm HKT in Berlin`, `9:00 in New York`, `now in Tokyo` | The time in another zone (abbreviations, IANA names like `Europe/Rome`, or city names) |

## Searching note totals

Start a sidebar search with `>`, `<`, or `=` to compare the result shown beside each note. The sidebar uses the last total in the note, or the last result when there is no total.

- `> 1,000 €` finds totals above 1,000 euros, using the current rates to compare other currencies.
- `< 50 kg` finds totals below 50 kilograms, including totals written in compatible units.
- `= 16:30` matches a result displayed at 16:30 in that result’s time zone.

Notes without a result or with incompatible units are excluded.

## Templates

A template is a note with fields written as `{{Name}}`: `Rent = {{Rent}}`. A field is just a name; the same name used twice is asked once. Pick a template in the ⌘N gallery (the preview shows example values and their results), fill in every field (Create stays off until you do) and Sumline makes a new note. Turn any note into your own template with More › Save as Template; its `{{…}}` become the fields. Your templates are saved in `templates.json` next to your notes. With Apple Intelligence on, the gallery can also write one from a description; only lines that calculate are kept.

Clicking a result copies it with its unit (`12.5 kg`); right-click for the other actions.

Choose **Export as PDF…** from File or More to preview the note receipt. It includes the note title and the lines that produced results, with the note's headline result in the final section. Use **Copy as text** for a plain-text copy or **Export PDF** to save it. Print still includes the full note.

## Keyboard

| Shortcut | Action |
|---|---|
| ⌘N | New note: opens the template gallery with Blank selected, so Return makes an empty note |
| ⌘O / ⌘S | Open (`.sumline`, `.numi`, text) / Export `.sumline` (File also has Export as Markdown and PDF) |
| ⌘P | Print the note with its results |
| ⇧⌘C | Copy the current line's result |
| ⌥⌘C | Copy the whole note with results (tab-separated) |
| ⌃⌥N | Open the Mini Window from any app (can be turned off in Settings) |
| ⇧⌘H | Toggle highlighting for selected text, or the current line when nothing is selected |
| ↩ | Copy the result in the Mini Window |
| ⌘↩ | Open the Mini Window calculation as a new note |
| Esc | Close the Mini Window |
| Tab / → | Accept an inline suggestion; Esc dismisses it |
