# Initial iPhone app

Open `iOS/ShabbatTimes.xcodeproj` in Xcode, select the ShabbatTimes scheme and
an iPhone simulator, then Run. The app links the local Swift package in the
repository root. The provisional minimum is iOS 17; the bundle identifier is
provisional. Physical-device builds require choosing your own signing team.
The project is checked in rather than requiring a project generator.

## Implemented in this first UI

- Saved calculation location is required; first launch does not assume a city.
- A small starter list of offline city-centre locations, manual coordinate
  entry, or a one-shot device location request (When In Use permission).
  Measured coordinates, optional altitude, accuracy, locality, country code
  and time zone are reviewed before saving. Geocoding may require a network;
  if it fails, the device time-zone suggestion must be verified by the user.
  No continuous tracking, accounts or storage on a server.
- Local settings persistence, festival convention and custom candle lighting,
  end method and elevation switch.
- The main screen uses the shared schedule service to display full periods,
  location, parashah, event times, qualifications and explicit unavailable
  times. In-app refresh is checked every minute while visible.
- Seasonal cards for Omer, Chanukah light count and rain-request date (not yet
  Chanukah lighting times or separate rain-prayer convention).
- User can enable or hide each seasonal display.
- The existing tests and an unsigned iOS Simulator build run in GitHub Actions.

## Not implemented yet

Actual widget extension, notifications, seasonal timing/preferences, date-range
schedule/export, Shortcuts, full city search, changes to location detection,
App Store icon, signing, device testing, UI tests and accessibility review.
No claim is made that a simulator build validates physical-device behaviour.
