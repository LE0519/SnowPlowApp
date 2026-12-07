import SwiftUI
import MapKit
import CoreLocation
import Observation

/// Gives address suggestions as you type.
@Observable
final class AddressSearch: NSObject, MKLocalSearchCompleterDelegate {
    var suggestions: [MKLocalSearchCompletion] = []
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
        // Favor results near where this phone last was.
        if let coordinate = CLLocationManager().location?.coordinate {
            completer.region = MKCoordinateRegion(
                center: coordinate,
                latitudinalMeters: 100_000,
                longitudinalMeters: 100_000
            )
        }
    }

    func update(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.count < 3 {
            suggestions = []
            completer.queryFragment = ""
        } else {
            completer.queryFragment = trimmed
        }
    }

    func clear() {
        suggestions = []
        completer.queryFragment = ""
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        suggestions = completer.results
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        suggestions = []
    }
}

/// An address box that suggests addresses while you type and saves the map location when you pick one.
struct AddressField: View {
    @Binding var text: String
    @Binding var latitude: Double?
    @Binding var longitude: Double?

    @State private var search = AddressSearch()
    @FocusState private var focused: Bool
    @State private var justPicked = false
    @State private var isSearching = false
    @State private var message: String?
    @State private var isLocating = false
    @State private var fixer = LocationFixer()

    private var hasLocation: Bool {
        latitude != nil && longitude != nil
    }

    private var textIsEmpty: Bool {
        text.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Address (start typing)", text: $text)
                .focused($focused)
                .autocorrectionDisabled()
                .onChange(of: text) { _, newValue in
                    if justPicked {
                        justPicked = false
                        return
                    }
                    // The address was edited by hand, so the old map location no longer applies.
                    latitude = nil
                    longitude = nil
                    message = nil
                    search.update(newValue)
                }

            if focused && !search.suggestions.isEmpty {
                ForEach(Array(search.suggestions.prefix(5)), id: \.self) { suggestion in
                    Button {
                        pick(suggestion)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(suggestion.title)
                                .foregroundStyle(.primary)
                            if !suggestion.subtitle.isEmpty {
                                Text(suggestion.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.borderless)
                }
            }

            Button {
                Task { await useCurrentLocation() }
            } label: {
                Label("Use my current location", systemImage: "location.fill")
            }
            .buttonStyle(.borderless)
            .disabled(isLocating)

            if isLocating {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Getting a GPS fix...")
                        .font(.caption)
                }
            }

            if hasLocation {
                Label("Map location saved", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
                if let message = message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if !textIsEmpty && !focused {
                HStack {
                    Button {
                        Task { await findOnMap() }
                    } label: {
                        Label("Find on map", systemImage: "mappin.and.ellipse")
                    }
                    .buttonStyle(.borderless)
                    .disabled(isSearching)

                    if isSearching {
                        ProgressView()
                    }
                }
                Text(message ?? "No map location yet. Pick a suggestion or tap Find on map.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    /// Drops the pin at the phone's current spot and fills in the address if it can.
    private func useCurrentLocation() async {
        isLocating = true
        message = nil
        defer { isLocating = false }

        guard let location = await fixer.currentFix() else {
            message = "Couldn't get your location. Make sure Location is allowed for SnowPlow in iPhone Settings, then try again outside."
            return
        }

        var address = ""
        if let places = try? await CLGeocoder().reverseGeocodeLocation(location), let place = places.first {
            let street = [place.subThoroughfare, place.thoroughfare]
                .compactMap { $0 }
                .joined(separator: " ")
            let parts = [street, place.locality ?? "", place.administrativeArea ?? ""]
                .filter { !$0.isEmpty }
            address = parts.joined(separator: ", ")
        }
        if address.isEmpty {
            address = String(
                format: "Pinned location (%.5f, %.5f)",
                location.coordinate.latitude,
                location.coordinate.longitude
            )
        }

        if address != text {
            justPicked = true
        }
        text = address
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        focused = false
        search.clear()

        let accuracy = Int(location.horizontalAccuracy.rounded())
        if accuracy <= 20 {
            message = "Saved your current spot (accurate to about \(accuracy) m)."
        } else {
            message = "Saved, but GPS is only accurate to about \(accuracy) m here. For a better pin, stand at the driveway in the open and try again."
        }
    }

    private func pick(_ suggestion: MKLocalSearchCompletion) {
        let full = [suggestion.title, suggestion.subtitle]
            .filter { !$0.isEmpty }
            .joined(separator: ", ")

        if full != text {
            justPicked = true
        }
        text = full
        focused = false
        search.clear()
        message = "Finding exact location..."

        let request = MKLocalSearch.Request(completion: suggestion)
        MKLocalSearch(request: request).start { response, error in
            DispatchQueue.main.async {
                if let item = response?.mapItems.first {
                    let coordinate = item.placemark.coordinate
                    latitude = coordinate.latitude
                    longitude = coordinate.longitude
                    message = nil
                } else {
                    message = "Could not find that location. Check your internet connection and try again."
                }
            }
        }
    }

    private func findOnMap() async {
        isSearching = true
        message = nil
        defer { isSearching = false }

        do {
            let placemarks = try await CLGeocoder().geocodeAddressString(text)
            if let location = placemarks.first?.location {
                latitude = location.coordinate.latitude
                longitude = location.coordinate.longitude
            } else {
                message = "No match found. Try adding the city and state."
            }
        } catch {
            message = "Could not look up that address. Check your internet connection and try again."
        }
    }
}
