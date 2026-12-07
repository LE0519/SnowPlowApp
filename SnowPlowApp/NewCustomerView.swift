import SwiftUI
import SwiftData

struct NewCustomerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var notes = ""
    @State private var address = ""
    @State private var latitude: Double?
    @State private var longitude: Double?
    @State private var radius: Double = 75
    @AppStorage("defaultRadius") private var defaultRadius = 75
    @Query private var existingProperties: [Property]
    @State private var isPriority = false
    @State private var deadlineMinutes: Int?

    private var canSave: Bool {
        let hasName = !name.trimmingCharacters(in: .whitespaces).isEmpty
        let hasAddress = !address.trimmingCharacters(in: .whitespaces).isEmpty
        return hasName || hasAddress
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Customer") {
                    TextField("Name (optional)", text: $name)
                    TextField("Notes", text: $notes, axis: .vertical)
                }

                Section("Property") {
                    AddressField(text: $address, latitude: $latitude, longitude: $longitude)
                    Stepper(
                        "Arrival radius: \(Int(radius)) m",
                        value: $radius,
                        in: 30...500,
                        step: 5
                    )
                    PriorityEditor(isPriority: $isPriority, deadlineMinutes: $deadlineMinutes)
                }
            }
            .navigationTitle("New Customer")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                radius = Double(defaultRadius)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let customer = Customer(
            name: name.trimmingCharacters(in: .whitespaces),
            notes: notes
        )
        modelContext.insert(customer)

        let trimmedAddress = address.trimmingCharacters(in: .whitespaces)
        if !trimmedAddress.isEmpty {
            let property = Property(
                address: trimmedAddress,
                latitude: latitude,
                longitude: longitude,
                radiusMeters: radius
            )
            modelContext.insert(property)
            property.customer = customer
            property.isPriority = isPriority ? true : nil
            property.deadlineMinutes = isPriority ? deadlineMinutes : nil
            RadiusFitter.shrinkOverlaps(around: property, in: existingProperties + [property])
        }

        try? modelContext.save()
        dismiss()
    }
}
