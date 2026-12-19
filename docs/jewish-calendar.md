# Jewish calendar and holy-day periods

The engine uses the conventional fixed Hebrew calendar, annual Torah-reading
cycle, and standard Israel or Diaspora festival observance. It is offline.
Civil dates refer to the daytime portion; an evening transition refers to the
following Hebrew date. This is a conventional local civil-date model, not a
ruling about the halachic international date line.

## Festival preference

- Automatic: use Israel only when the selected location has country code IL.
  All other or unknown country codes default to Diaspora, even in the Israel
  time zone (for example, at sea). The eventual location picker should supply
  country codes, and settings should show the resolved convention.
- Israel or Diaspora: override the automatic choice regardless of location.
- Rosh Hashanah is always two days. Yom Kippur is always one. Sukkot, Pesach,
  Shavuot and Shemini Atzeret/Simchat Torah follow the selected convention.
- Chol Hamoed is identifiable but not classified as a full holy day unless it
  is Shabbat. Other commemorations and fast days are outside this core's scope.
- In Israel Shemini Atzeret and Simchat Torah share a date.

## Events and periods

Each run of adjacent full holy days forms one period. The evening before the
first holy day receives pre-sunset lighting. A holy day leading into Shabbat
also receives pre-sunset lighting (from an existing flame). Shabbat into
festival or festival into festival receives lighting after the configured
nightfall, from an existing flame. The Shabbat-to-festival transition carries
a separate marker for Havdalah incorporated into festival Kiddush, not final
Havdalah. The final night receives the end/Havdalah event.

A period query intentionally returns entire intersecting periods by nominal
evening date. For printable date-range exports a later service must filter
individual timed events by their actual local civil date, including cross-
midnight events. Display text, conservative rounding and choosing the current
period based on wall-clock time are separate upcoming work. Special ritual
instructions and early-lighting customs are not inferred by this engine.

As agreed, if either sunrise or sunset does not occur on the nominal local
civil date, no observance time is supplied, even with fixed-minute nightfall.
If both occur but the angular nightfall threshold is unavailable, pre-sunset
lighting remains available. Calendar events remain visible with a typed
unavailable reason.

## References

- Dershowitz and Reingold, *Calendrical Calculations*, 4th ed., chapter 8,
  equations 8.20–8.21 (mean lunation and postponements).
- [JewFAQ, year-type table of paired Torah portions](https://www.jewfaq.org/jewish-calendar-calculation);
  conventional Diaspora pair data expressed as first portion indices.
- [OU Torah, Why Israel and Chutz La’Aretz Read Different Parshas](https://outorah.org/p/49153/),
  including Israel adjustments and Shulchan Aruch OC 428:4.
- [Chabad, Holiday Havdalah](https://www.chabad.org/library/article_cdo/aid/611296/jewish/Holiday-Havdalah.htm);
  Rambam, Hilchot Shabbat 29:18.
- [Hebcal Diaspora 5786](https://www.hebcal.com/holidays/2025-2026) and
  [Hebcal's Israel 2026 calendar](https://www.hebcal.com/hebcal?D=off&M=on&b=18&c=on&d=off&geo=geoname&geonameid=293725&i=on&lg=s&maj=on&mf=on&min=on&mod=on&molad=off&mvch=off&nx=on&o=off&s=on&ss=on&ue=off&v=1&year=2026&ykk=off&yt=G&yzkr=off).

Regression tests check known dates, leap months, festival overlap, the reading
cycle in every possible year pattern in both modes, and the distinct schedules
in May and June 2026. The rules still require review before public release.
