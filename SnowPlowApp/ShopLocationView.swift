import SwiftUI

/// Where the trucks start from. Saved on this phone.
struct ShopLocationView: View {
    @AppStorage("shopAddress") private var shopAddress = ""
    @AppStorage("shopLat") private var shopLat = 0.0
    @AppStorage("shopLon") private var shopLon = 0.0

    private var latitude: Binding<Double?> {
        Binding(
            get: { shopLat == 0 && shopLon == 0 ? nil : shopLat },
            set: { shopLat = $0 ?? 0 }
        )
    }

    private var longitude: Binding<Double?> {
        Binding(
            get: { shopLat == 0 && shopLon == 0 ? nil : shopLon },
            set: { shopLon = $0 ?? 0 }
        )
    }

    var body: some View {
        Form {
            Section {
                AddressField(text: $shopAddress, latitude: latitude, longitude: longitude)
            } footer: {
                Text("Where your trucks start from. The route planner can start any truck here. This is saved on this phone only.")
            }

            if !shopAddress.isEmpty {
                Section {
                    Button("Clear shop location", role: .destructive) {
                        shopAddress = ""
                        shopLat = 0
                        shopLon = 0
                    }
                }
            }
        }
        .navigationTitle("Shop location")
        .navigationBarTitleDisplayMode(.inline)
    }
}
