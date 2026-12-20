# Solar year diagnostics

Run from the repository root on a Mac with Xcode or a Swift toolchain installed:

```sh
swift run solar-year 2026 Melbourne -37.814 144.96332 Australia/Melbourne --country AU > melbourne-2026.csv
```

Open the CSV in Numbers or Excel. Repeat for other cities and years (1901–2099).
Use the reference provider's exact latitude, longitude, timezone and conventions; a named
city does not uniquely identify the coordinates. All output is local and offline.

Defaults: sea-level sunset, 18 minutes before sunset, 8.5 degrees nightfall, automatic
Israel/diaspora (unknown country defaults to diaspora). Optional arguments:
`--lighting 18`, `--degrees 8.5` or `--minutes 50`, `--elevation 30` (enables
correction), `--country IL`, `--observance israel|diaspora|automatic`.

Every Gregorian civil date has a row, even on weekdays. The raw sunrise, sunset,
lighting candidate and nightfall timestamps include seconds and fractional seconds,
local date and UTC offset. Fractional digits are numerical output, not a claim of
physical astronomical accuracy. Candidate times are not religious events on ordinary days.
The candidate rounding columns show nearest minute versus conservative down/up.
Event columns indicate the actual scheduled holy-day transition, its raw instant,
nearest-minute alternative and the app's conservative displayed time (same rounding
implementation as the app). Event rows use the nominal evening date; the timestamp
itself includes its actual local date, including any midnight crossing.
Unavailable times are empty and the reason is provided. A skipped civil date is
explicitly marked. Location and convention metadata accompany each row.
This diagnostic is not a printable religious schedule.

For comparison, import a reference year's times into a spreadsheet; join by local
date and event type (rather than relying on the row number). Calculate differences
in seconds or minutes for each rounding policy. Match actual dates for events that
cross midnight. A comparison with a rounded published reference cannot reveal its
exact raw seconds. Test across daylight-saving changes, seasons and hemispheres.
Do not publish personal coordinate exports without consent.
