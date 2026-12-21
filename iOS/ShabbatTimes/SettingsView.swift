import SwiftUI
import ShabbatTimesCore

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AppSettings
    @State private var error = false
    let onSave: (AppSettings) -> Void

    init(settings: AppSettings, onSave: @escaping (AppSettings) -> Void) {
        _draft = State(initialValue: settings)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Festival observance", selection: $draft.festivalPreference) {
                        Text("Automatic").tag(FestivalPreference.automatic)
                        Text("Israel").tag(FestivalPreference.israel)
                        Text("Diaspora").tag(FestivalPreference.diaspora)
                    }
                    if let place = draft.place, let location = try? place.calculationLocation {
                        LabeledContent("Using", value: draft.festivalPreference.resolve(at: location) == .israel ? "Israel" : "Diaspora")
                    }
                    Stepper("Candle lighting: \(draft.lightingMinutes) min before sunset",
                            value: $draft.lightingMinutes, in: 0...180)
                    Picker("Shabbat / Yom Tov end", selection: $draft.endMethod) {
                        Text("Solar depression").tag(EndMethod.degrees)
                        Text("Minutes after sunset").tag(EndMethod.minutes)
                    }
                    if draft.endMethod == .degrees {
                        TextField("Degrees below horizon", value: $draft.endDegrees, format: .number)
                            .keyboardType(.decimalPad)
                        HStack {
                            ForEach([7.083, 8.5, 16.1], id: \.self) { value in
                                Button(value.formatted(.number) + "°") { draft.endDegrees = value }
                                    .buttonStyle(.borderless)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    } else {
                        Stepper("\(draft.endMinutes) min after sunset", value: $draft.endMinutes, in: 1...180)
                    }
                    Toggle("Use elevation", isOn: $draft.useElevation)
                } header: {
                    Text("Calculation customs")
                } footer: {
                    Text("Elevation is off by default. Confirm the conventions used by your community. Rosh Hashanah remains two days in both festival modes.")
                }

                Section("Seasonal display") {
                    Toggle("Chanukah", isOn: $draft.showChanukah)
                    Toggle("Sefirat HaOmer", isOn: $draft.showOmer)
                    Toggle("V’tein Tal U’Matar", isOn: $draft.showRain)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            _ = try draft.timingPreferences
                            if draft.useElevation, let place = draft.place, place.elevation == nil {
                                throw CalculationError.missingElevation
                            }
                            onSave(draft)
                            dismiss()
                        } catch { self.error = true }
                    }
                }
            }
            .alert("Check calculation values and saved elevation", isPresented: $error) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}

struct PlacePicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var place: SavedPlace
    @State private var elevationText: String
    @State private var error: String?
    let onSelect: (SavedPlace) -> Void

    init(initial: SavedPlace?, onSelect: @escaping (SavedPlace) -> Void) {
        var starting = initial ?? SavedPlace(name: "", latitude: 0, longitude: 0,
            timeZoneID: TimeZone.current.identifier, countryCode: nil)
        starting.measured = false
        starting.horizontalAccuracy = nil
        _place = State(initialValue: starting)
        _elevationText = State(initialValue: starting.elevation.map { String($0) } ?? "")
        self.onSelect = onSelect
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Manual coordinates") {
                    TextField("Name (optional)", text: $place.name)
                    TextField("Latitude", value: $place.latitude, format: .number)
                        .keyboardType(.numbersAndPunctuation)
                    TextField("Longitude", value: $place.longitude, format: .number)
                        .keyboardType(.numbersAndPunctuation)
                    Picker("Time zone", selection: $place.timeZoneID) {
                        ForEach(Array(Set(TimeZone.knownTimeZoneIdentifiers + [place.timeZoneID])).sorted(), id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                    TextField("Country code (e.g. AU)", text: Binding(
                        get: { place.countryCode ?? "" }, set: { place.countryCode = $0 }))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("Elevation above sea level (m)", text: $elevationText)
                        .keyboardType(.numbersAndPunctuation)
                    Button("Display these coordinates", action: selectManual)
                }
                Section("City") {
                    ForEach(SavedPlace.presets) { preset in
                        Button(preset.name) { onSelect(preset); dismiss() }
                    }
                }
            }
            .navigationTitle("Select location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .alert("Check location", isPresented: Binding(
                get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) { error = nil }
            } message: { Text(error ?? "") }
        }
    }

    private func selectManual() {
        let country = (place.countryCode ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard country.isEmpty || (country.count == 2 && country.allSatisfy { $0.isASCII && $0.isLetter }) else {
            error = "Enter a two-letter country code or leave it blank."
            return
        }
        let elevation = elevationText.trimmingCharacters(in: .whitespacesAndNewlines)
        let altitude = elevation.isEmpty ? nil : Double(elevation)
        guard elevation.isEmpty || (altitude?.isFinite == true) else {
            error = "Enter a valid elevation in metres or leave it blank."
            return
        }
        place.name = place.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if place.name.isEmpty { place.name = place.coordinateName }
        place.countryCode = country.isEmpty ? nil : country
        place.elevation = altitude
        do {
            _ = try place.calculationLocation
            onSelect(place)
            dismiss()
        } catch { self.error = "Check coordinates, time zone and elevation." }
    }
}
