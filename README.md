# Shabbat Times

A small, standalone iPhone application for calculating and displaying Shabbat and Yom Tov candle-lighting and end times. Designed for ordinary users, not programmers. No account, server, Lua interpreter or HomeKit setup is needed for the core experience.

Status: Swift calculation core, shared schedule service and initial iPhone UI implemented. See [schedule service](docs/schedule-service.md). The title is provisional.

## Running the initial app

Open `iOS/ShabbatTimes.xcodeproj` in Xcode on a Mac, select the ShabbatTimes scheme and an iPhone simulator, then Run. The provisional minimum is iOS 17. No external package dependencies or signing credentials are needed for the simulator. See [iPhone app notes](docs/ios-app.md).

## Solar calculation diagnostics

Generate a full-year CSV of raw solar times, nearest-minute alternatives and conservatively rounded observance events using `swift run solar-year`. See [diagnostic instructions](docs/solar-year-diagnostics.md).

## Version 1 goals

- Show the next consecutive period of Shabbat and/or Yom Tov, with each relevant candle-lighting time and the final end time.
- Provide Home Screen and Lock Screen widgets that retain their usefulness without routinely opening the app.
- Provide optional, locally scheduled reminders.
- Include Chanukah lighting, Sefirat HaOmer and the annual V'tein Tal U'Matar switch; see [seasonal observances](docs/seasonal-observances.md).
- Produce printable and copyable schedules for any selected date range.
- Expose a modest read-only calculation interface through Apple Shortcuts/App Intents.
- Perform calendar and astronomical calculations offline, using one shared, independently testable calculation engine.

Home automation and direct messaging are not required for version 1.

## 1. Calendar and time calculations

### Holy-day periods

Determine days on which Shabbat or Yom Tov restrictions apply, respecting the selected Israel/diaspora observance convention. Treat adjacent holy days as a single uninterrupted period, even if a festival and Shabbat are adjacent.

The current period is the one in progress, or the next future period if none is in progress. The display advances after the final end time, not at midnight.

Examples:
- An ordinary Shabbat: Friday candle lighting and Saturday end.
- Pesach starting on Saturday night in the diaspora: display Friday candle lighting, Saturday-night candle lighting, Sunday-night candle lighting and Monday-night end, from the end of the previous period.
- Rosh Hashanah starting Monday night: show the preceding Shabbat until it ends, then Monday and Tuesday candle lighting and Wednesday end.
- A two-day festival followed immediately by Shabbat: include all applicable transitions and the final Shabbat end.

Generate individual typed events, not only one daily time. Distinguish pre-sunset lighting, lighting after nightfall, Shabbat/festival transitions, and final end of the uninterrupted period. Intermediate transitions may have special ritual requirements; do not imply that an ordinary Havdalah is performed at every transition. Explicitly label “after” where applicable. Decide and document precise wording and rules before release.

### Location and civil time

Represent a calculation location by a display name, latitude/longitude, optional measured elevation and accuracy, and an IANA time-zone identifier (e.g. Australia/Melbourne). Offer named-place selection and a “Use Current Location” button that captures the device coordinates and, when valid, elevation. Reverse-geocode to a suitable locality or suburb and mark a measured rather than named-city location with an asterisk (e.g. Melbourne (Caulfield)*). The label is for display; calculations use the captured coordinates. Explain the asterisk without revealing the street address or exact coordinates on widgets or exports. The captured location remains fixed until deliberately changed; optional automatic travel handling is a separate design decision.

Calculate solar events as absolute instants, using the selected location's civil date; format them with the offset for that instant, not today's offset. Use named time zones and system date/calendar facilities. Test daylight-saving changes, half-hour and other fractional offsets, southern and northern hemispheres, year boundaries, and times close to midnight. Do not silently substitute the device's location or time zone for the selected one.

When location verification is requested but unavailable, show the last known calculation location and indicate that it is not confirmed current. On saving a location, regenerate the widget schedule (and, once implemented, replace scheduled reminders). Temporary lookups change only the app display. Show the calculation location on widgets and exports. A timezone change alone is not sufficient to detect travel.

### Calculation conventions

Use the [published Chabad calculation methodology](https://www.chabad.org/library/article_cdo/aid/3209349/jewish/About-Our-Zmanim-Calculations.htm) as the default: sea-level sunset at a solar depression of 0.833°, candle lighting 18 minutes before sunset (unless the user selects a local custom), and the end of Shabbat/Yom Tov at 8.5° solar depression. Use the same configured end/nightfall convention for after-nightfall lighting transitions. Distinguish astronomical events from customary offsets in the engine.

Elevation correction is deliberately off by default even when measured elevation is available. Offer an explicit override; capture measured elevation where valid, but never silently apply it. Store and expose the selected calculation convention, including elevation mode. Latitude and longitude are used precisely regardless of elevation mode. The actual visual horizon may differ from an ideal sea-level horizon; conventional published times are the intended default.

Offer configurable candle-lighting minutes (including common presets), and end times specified either by custom solar depression (including 7.083°, 8.5°, 16.1°) or by fixed minutes after sunset (including 42, 50, 72); these are distinct methods, not universally equivalent. Support Israel and diaspora observance, defaulting to the selected location's local convention with an explicit override. Rosh Hashanah remains two days in both modes. Establish rounding rules and review exceptional calendar transitions before release. If either sunrise or sunset is absent, withhold all observance times; if angular nightfall alone is absent, retain pre-sunset lighting but mark nightfall unavailable. Return an explicit unavailable result rather than fabricate a time.

Use [Hebcal's published calculation conventions](https://www.hebcal.com/home/4463/candle-lighting-havdalah-fast-times) and [solar methodology](https://www.hebcal.com/home/94/how-accurate-are-candle-lighting-times) as independent reference material.

Use independently validated calendar and solar algorithms. Local civil midnight is not the beginning of a Jewish date. Parashah and festival names should be available for display; verify Israel/diaspora differences, leap years and festival readings.

## 2. Application experience

Keep the main screen focused on the current/next holy-day period:
- Location, period name, dates and all candle-lighting events, with final end time.
- Settings for location, observance, calculation methods, display preferences and notification preferences.
- Date-range schedule view with export/share/print actions.
- Readable time formatting following the user's preferences; accessible type sizes, VoiceOver labels and adequate contrast.

No programming UI, login, advertising or mandatory permissions. Explain optional location and notification permission requests in context. No network dependency for the calculation engine. If a place lookup uses network services, manual location selection must still be possible.

## 3. Widgets

Use WidgetKit and SwiftUI. Provide small and medium Home Screen layouts and compact Lock Screen layouts. Additional sizes and Apple Watch complications may follow later.

Display the current/next consecutive holy-day period. Do not present a distant festival in place of an intervening independent Shabbat. Retain events from an ongoing period as appropriate, distinguishing elapsed and upcoming times without losing essential labels.

Adapt content to both the selected widget size and the number of relevant events:
- Always identify calculation location, including a stale/unconfirmed location indicator when necessary.
- Prioritise the next candle-lighting event, then subsequent lighting times in the period, then final end time.
- Show period names, dates and parashah where space permits.
- Use compact labels and alternate layouts, rather than tiny text; if all events cannot fit, indicate that more are available. Do not imply that a truncated list is exhaustive.
- Tap to open the full schedule in the app.

Generate future WidgetKit timeline entries locally from the shared engine, with an appropriate reload policy. Recalculate when configuration changes. Widget updates are not an exact-timing guarantee; do not depend on them for notifications or automation. Test outside Xcode as well as in previews.

## 4. Notifications

Opt-in local notifications for upcoming Shabbat/festival times and candle-lighting reminders. The user chooses reminder lead times and can disable individual categories.

Calculate notification fire instants in advance; use unique identifiers derived from the event and reminder type, reconcile pending requests with desired requests, and avoid duplicate delivery. On changes to location or conventions, remove obsolete requests and rebuild the schedule.

Schedule a rolling horizon within the platform's pending-notification limits. Replenish on app launch and best-effort background refresh. Make it possible for a Shortcut to refresh reminders, if useful. Background refresh is not guaranteed, so display a clear warning when the schedule is nearing expiry or permission is unavailable. Widget timeline generation is not a substitute for scheduling notifications.

## 5. Schedule export

For a user-selected inclusive local civil-date range, generate a chronologically ordered schedule of all applicable lighting and end events, using the same calculation engine and settings as the widget.

Version 1:
- Copy/share plain text, formatted with dates, occasions, explicit “after” qualifications and times.
- Printable PDF and standard system sharing/printing.
- CSV for spreadsheet use.

Include city, time zone, date range, year, calculation conventions and relevant qualifications. Include events by their actual local date, even when a period overlaps a date-range boundary. Ensure an event that falls outside the range is not silently included. Calendar (.ics) export is a candidate follow-up, after deciding event naming and calendar semantics.

## 6. Shortcuts / App Intents

Expose calculations as structured data and, where convenient, formatted text. The initial API should be small; do not prematurely commit to a full automation API.

Candidate actions:
- Get next holy-day period (lighting and end events).
- Get holy-day events in a date range.
- Get formatted schedule or weekly report.
- Refresh local reminders (optional, explicitly a maintenance action rather than a read-only query).

Use the saved location/settings by default. Consider explicit location/date overrides after defining their user experience. Prefer typed dates and structured results (including event types, location and qualifications), not ambiguous bare clock strings. The exact App Intent schema and action names remain to be decided.

Users may assemble their own weekly personal automation or send the resulting report via Shortcuts' Send Message action. The app will not create personal automations automatically or send messages itself.

## 7. Architecture

Use native Swift and SwiftUI. Keep the calculation engine in an independent Swift package usable by the app, widget and App Intents without importing UI frameworks. No dependency on the Lua IDE.

Proposed layers:
1. Calendar domain and date conversion; event/period modelling.
2. Solar calculations, local time conversion and configurable halachic conventions.
3. Shared settings and schedule/query service.
4. Main application, widgets, notifications, export and intents as separate adapters.

Use a shared App Group container for configuration and any cached data needed by app extensions. Keep calculations deterministic and offline. Use stable event types and identifiers. Treat failures and unavailable results as first-class outcomes.

Deployment target, supported languages, library dependencies and licensing of any external algorithms/data remain to be chosen. Use only dependencies compatible with the project's distribution and licence. Never commit signing credentials or personal information.

## 8. Development plan

### Phase 0 — specification and verification plan
- Finalise calendar/astronomy reference sources and supported calculation conventions.
- Choose minimum iOS target and project structure.
- Create reference fixtures for ordinary Shabbat, adjacent Shabbat/festival periods, diaspora/Israel, Rosh Hashanah, leap years, DST and location differences.

### Phase 1 — calculation engine
- Implement location/date/settings models and calendar/solar calculations.
- Generate typed events and consecutive periods.
- Validate results against independent published reference data, with documented rounding/tolerance.
- Add automated regression tests before building the UI.

### Phase 2 — basic standalone app
- Main screen, location configuration, preferences and date-range schedule.
- Test travel, timezone changes, failure cases and accessibility.

### Phase 3 — widgets
- Shared settings and timeline provider.
- Adaptive layouts, automatic transition to next period, deep links.
- Verify configuration changes and stale-location behaviour on real hardware.

### Phase 4 — notifications, export and Shortcuts
- Permission flow, deterministic rescheduling, expiry handling.
- Copy/share, print/PDF and CSV.
- Minimal App Intents and a documented example weekly reporting Shortcut.

### Phase 5 — release readiness
- Audit calendar correctness and user-visible wording with knowledgeable reviewers.
- Verify physical-device widgets, notifications and Shortcuts, including locked-phone behaviour.
- Set up CI for calculation tests and iOS builds; document Xcode setup.
- App Store metadata, privacy disclosures, licence and distribution decisions.

## 9. Out of scope for version 1

- HomeKit control, recurring or one-shot home triggers and verification of installed automations.
- Sending iMessages directly or designing an exhaustive Shortcuts API.
- Lua integration or an exposed scripting environment.
- Server accounts, subscriptions, or a general Jewish calendar/zmanim suite beyond agreed requirements, including the three seasonal observances above.
- Donations/payment integration, pending a separate distribution decision.

## 10. Acceptance criteria

- Reference fixtures agree with the chosen documented methods and published times to the defined precision.
- A three-day period includes every correct lighting transition and its final end; separate periods never merge.
- Widget and app use identical calculation results and settings.
- Times are correct across DST changes; travel does not silently show old-location times as current.
- Notifications are not duplicated, and the user can see when reminders are not configured or need replenishing.
- Exported schedules agree with in-app results and explicitly identify location and conventions.
- Core calculations work in airplane mode.
- Unavailable astronomical events are explicitly flagged, never invented.

## Open decisions

- App name and visual design.
- Exact timing algorithms, reference fixtures, rounding, high-latitude handling and transition wording. Default calculation convention, elevation mode, polar policy and overridable local festival convention are agreed.
- Detailed location selection UX, optional automatic travel detection and reminder defaults.
- Exact App Intent schema and whether calendar export ships in version 1.
- Minimum iOS version and distribution/licence (MIT proposed; confirm before adding the licence).

### Home Screen widget

The iOS project includes a WidgetKit extension (small, medium and large). Launch the app and save a location before adding **Shabbat & Yom Tov** from the widget gallery. The widget uses the same saved location, observance and rounding as the app. It prepares a two-week timeline and requests a replacement about every six hours; exact execution of timeline updates is controlled by iOS.

On a physical iPhone, select the same signing team for both targets in Xcode. Both targets require the App Groups capability and the same group identifier, `group.com.joeinaustralia.shabbattimes`. If your team requires a different identifier, update both entitlements and `WidgetSettingsStore.groupID` together. App Group provisioning depends on the developer account; the unsigned simulator build alone cannot verify provisioning or widget data sharing.

Use **Current location** or **Select location** on the main screen to preview times. Save commits the displayed concrete location to the widget; Cancel restores the previously saved place. Current location updates while the app is open, not in the background. Settings controls calculation customs rather than the selected location.

If location permission extends to widgets, the widget attempts a brief location check during timeline refreshes. It warns when the phone appears more than 25 km from the saved location, taking the estimated accuracy into account; it never automatically changes the saved location. If it cannot confirm the distance, it indicates that the location is not verified. iOS controls refresh frequency, so the warning is not a real-time travel alert. The small widget prioritizes event times over optional seasonal labels, and the medium widget uses two columns for longer periods.
