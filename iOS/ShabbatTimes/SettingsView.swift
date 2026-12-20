import SwiftUI
import ShabbatTimesCore

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AppSettings
    @State private var place: SavedPlace
    @State private var elevationText: String
    @State private var error: String?
    @StateObject private var capture = LocationCapture()
    let onSave: (AppSettings) -> Void

    init(settings: AppSettings, onSave: @escaping (AppSettings) -> Void) {
        _draft = State(initialValue: settings)
        let saved = settings.place ?? SavedPlace(name: "", latitude: 0, longitude: 0,
            timeZoneID: TimeZone.current.identifier, countryCode: nil)
        _place = State(initialValue: saved)
        _elevationText = State(initialValue: saved.elevation.map { String($0) } ?? "")
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        capture.start()
                    } label: {
                        Label("Use Current Location", systemImage: "location")
                    }
                    .disabled(capture.busy)
                    if capture.busy { ProgressView() }
                    if !capture.status.isEmpty {
                        Text(capture.status).font(.footnote).foregroundStyle(.secondary)
                    }
                    Menu {
                        ForEach(SavedPlace.presets) { preset in
                            Button(preset.name) { select(preset) }
                        }
                    } label: {
                        Label("Choose a city", systemImage: "building.2")
                    }
                    Button("Enter coordinates manually") {
                        select(SavedPlace(name: "", latitude: 0, longitude: 0,
                            timeZoneID: TimeZone.current.identifier, countryCode: nil))
                    }
                    TextField("Location name", text: $place.name)
                    if place.measured {
                        Text("* Measured location").font(.caption).foregroundStyle(.secondary)
                        LabeledContent("Latitude", value: place.latitude.formatted(.number.precision(.fractionLength(5))))
                        LabeledContent("Longitude", value: place.longitude.formatted(.number.precision(.fractionLength(5))))
                        if let accuracy = place.horizontalAccuracy {
                            Text("Estimated accuracy: \(accuracy.formatted(.number.precision(.fractionLength(0)))) m")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    } else {
                        TextField("Latitude", value: $place.latitude, format: .number)
                            .keyboardType(.numbersAndPunctuation)
                        TextField("Longitude", value: $place.longitude, format: .number)
                            .keyboardType(.numbersAndPunctuation)
                    }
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
                } header: {
                    Text("Calculation location")
                } footer: {
                    Text("Times use this saved location, not your phone’s changing location. An asterisk denotes a measured location. Verify the time zone and country when entering coordinates.")
                }

                Section {
                    Picker("Festival observance", selection: $draft.festivalPreference) {
                        Text("Automatic").tag(FestivalPreference.automatic)
                        Text("Israel").tag(FestivalPreference.israel)
                        Text("Diaspora").tag(FestivalPreference.diaspora)
                    }
                    if let location = try? place.calculationLocation {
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
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onChange(of: capture.result) { _, new in
                if let new { select(new) }
            }
            .alert("Check settings", isPresented: Binding(
                get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) { error = nil }
            } message: { Text(error ?? "") }
        }
    }

    private func select(_ selected: SavedPlace) {
        place = selected
        elevationText = selected.elevation.map { String($0) } ?? ""
    }

    private func save() {
        let name = place.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { error = "Choose or name a location first."; return }
        let country = (place.countryCode ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard country.isEmpty || (country.count == 2 && country.allSatisfy { $0.isASCII && $0.isLetter }) else {
            error = "Enter a two-letter country code, or leave it blank if unknown."
            return
        }
        let elevation = elevationText.trimmingCharacters(in: .whitespacesAndNewlines)
        let altitude = elevation.isEmpty ? nil : Double(elevation)
        guard elevation.isEmpty || (altitude?.isFinite == true) else {
            error = "Enter a valid elevation in metres, or leave it blank."
            return
        }
        if draft.useElevation && altitude == nil {
            error = "Enter an elevation or turn elevation correction off."
            return
        }
        place.name = name
        place.countryCode = country.isEmpty ? nil : country
        place.elevation = altitude
        draft.place = place
        do {
            _ = try draft.configuration
            onSave(draft)
            dismiss()
        } catch {
            self.error = "Check coordinates, time zone and calculation values."
        }
    }
}
