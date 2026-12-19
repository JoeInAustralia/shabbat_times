# Solar calculation core

Run `swift test` from the repository root (Swift 5.9 or later).
The Swift package has no external dependencies. Its outputs are absolute
Foundation Date instants; display and notification code must use the selected
location's time zone and the appropriate event rounding policy.

## Conventions

- Default: 18 minutes before sunset; nightfall at 8.5° solar depression.
- Sunset uses a geometric solar centre altitude of −0.833° (standard
  atmospheric refraction and solar radius approximation).
- Elevation is ignored by default. Opting in uses the ideal geometric horizon
  dip for positive elevation above sea level, not terrain or building
  obstruction. Negative heights are treated as sea level. Missing elevation
  when requested is an error. Fixed-minute nightfall follows adjusted sunset;
  angular nightfall is relative to the level geometric horizon.
- The Gregorian date is resolved in the selected IANA time zone (including DST).
  An event may cross civil midnight; its absolute instant remains correct.
- The core reports astronomical candidates on any day, not actual Jewish
  observances; the Jewish calendar and schedule layer consumes these candidates.
  No city catalogue, location acquisition, display rounding, widget,
  notification or HomeKit code yet.
- The provisional supported year range is 1900–2100; configurable offsets
  are 0–180 minutes before sunset and 1–180 minutes after sunset; angular
  nightfall is greater than 0.833° and at most 30°. These bounds are input
  sanity checks, not statements about accepted halachic customs.
- Unavailable crossings return nil; no fabricated polar fallback.
  A one-minute crossing search can miss exceptionally brief excursions
  near polar-day boundaries. Either missing sunrise or missing sunset suppresses
  all times; angular nightfall alone may be unavailable.
  Threshold times are approximate; real weather and horizon conditions vary.

## References and regression fixtures

Solar coordinates and equation of time follow the Meeus/NOAA formulation:
[NOAA Solar Calculation Details](https://gml.noaa.gov/grad/solcalc/calcdetails.html)
and [NOAA calculation equations](https://gml.noaa.gov/grad/solcalc/solareqns.PDF).

The tests compare the standard convention to these published local times,
with a two-minute tolerance (published minute granularity and minor coordinate
and algorithm differences):

| Local date | Event | Reference |
| --- | --- | --- |
| 2026-06-19 | Candle lighting | 16:49 |
| 2026-06-20 | Nightfall | 17:51 |
| 2026-12-18 | Candle lighting | 20:22 |
| 2026-12-19 | Nightfall | 21:28 |

Sources: [Hebcal Melbourne 5786](https://www.hebcal.com/hebcal?M=on&b=18&c=on&geo=geoname&geonameid=2158177&lg=a&maj=on&mf=on&min=on&mod=on&nx=on&s=on&ss=on&ue=off&v=1&year=5786&yt=H);
[Hebcal Melbourne City Centre, December 18–19 2026](https://www.hebcal.com/shabbat?M=on&b=18&geonameid=11523810&lg=s&set=off&ue=off)
(the latter page is a rolling weekly view).
The fixtures are checks against another published calculation, not a
certification of local halachic practice.
