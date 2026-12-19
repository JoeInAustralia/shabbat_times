# Shared schedule service

`ScheduleService` accepts a calculation location, timing preferences, and
festival preference in a single `ScheduleConfiguration`. It has no dependency
on a device clock, user interface or network. Callers supply an absolute instant
or inclusive date range explicitly.

- `currentOrNext(at:)` returns the complete current/next consecutive period,
  its events, phase, configuration, and the next display refresh instant.
  It advances at final Havdalah, not at midnight or at an intermediate lighting.
  Ordinary days never replace an intervening Shabbat with a later festival.
- The display phase starts at the first listed candle-lighting time; it is
  not a halachic determination of an individual's acceptance of Shabbat.
- `events(from:through:)` returns individual chronological events by actual
  local civil date, with adjacent evening dates considered when an event
  crosses midnight. Unavailable events appear on their nominal evening date
  with their explicit reason. A range never includes an available event
  merely because its period overlaps the range.
- Shared service instants use conservative minute rounding: pre-sunset
  lighting rounds down, after-nightfall lighting and Havdalah round up.
  Low-level astronomical calculations remain unrounded. These are provisional
  display conventions; review before release. All adapters should use the
  service rather than independently rounding raw values.
- If final Havdalah cannot be calculated, the service retains the period and
  flags the phase as indeterminate when appropriate. It advances the display
  after the end of that nominal civil date, without claiming midnight is a
  religious end time or generating a Havdalah event at midnight.
- A refresh instant is a UI/timeline scheduling suggestion only. Actual
  widget refresh is controlled by the platform; notifications need their own
  scheduling adapter. Unavailable times must never trigger automations.

The supported calculation date range is provisionally 1900–2100, and a
complete period/query at an extreme endpoint may need adjacent dates outside
that range and return an error.

The regression suite covers ordinary rollover, the three-day Pesach example,
separated periods, midnight-crossing Havdalah, local-date ranges, rounding,
polar cases, Israel override and a Gregorian year boundary.

Persisted settings, UI formatting, actual notification scheduling, timeline
installation and date-range export formatting are subsequent steps.
