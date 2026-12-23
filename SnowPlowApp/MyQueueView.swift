import SwiftUI
import SwiftData
import MapKit

enum MapsLauncher {
    /// Opens Apple Maps with driving directions to a property.
    static func drive(to property: Property) {
        guard let lat = property.latitude, let lon = property.longitude else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon)))
        item.name = property.displayName
        item.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }
}

/// The properties the owner has lined up for the person using this phone.
struct MyQueueView: View {
    @Environment(AuthService.self) private var auth
    @Query(sort: \Storm.startedAt, order: .reverse) private var storms: [Storm]
    @Query private var properties: [Property]
    @Query private var queues: [DriverQueue]

    private var activeStorm: Storm? {
        storms.first { $0.isActive }
    }

    private var items: [Property] {
        guard let uid = auth.userID,
              let queue = QueueActions.queue(for: uid, in: queues),
              QueueActions.applies(queue, to: activeStorm) else { return [] }
        return QueueActions.properties(in: queue, from: properties)
    }

    var body: some View {
        let list = items
        let nextID = list.first(where: { !isFinished($0) })?.persistentModelID
        List {
            if list.isEmpty {
                Section {
                    Text("Nothing is lined up for you right now.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, property in
                        row(index: index, property: property, isNext: property.persistentModelID == nextID)
                    }
                } footer: {
                    Text("This is the owner's suggested order. Use your own judgment if things change.")
                }
            }
        }
        .navigationTitle("Your queue")
    }

    private func isFinished(_ property: Property) -> Bool {
        guard let storm = activeStorm else { return false }
        return property.isDone(in: storm)
    }

    private func isWorking(_ property: Property) -> Bool {
        guard let storm = activeStorm else { return false }
        return property.isInProgress(in: storm)
    }

    @ViewBuilder
    private func row(index: Int, property: Property, isNext: Bool) -> some View {
        let finished = isFinished(property)
        HStack(alignment: .top, spacing: 12) {
            Text("\(index + 1)")
                .font(.headline)
                .foregroundStyle(finished ? Color.secondary : Color.white)
                .frame(width: 32, height: 32)
                .background(Circle().fill(finished ? Color.green.opacity(0.25) : (isNext ? Color.blue : Color.gray)))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if property.isPriorityFlag {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.orange)
                    }
                    Text(property.displayName)
                        .font(.headline)
                        .strikethrough(finished)
                }
                if !property.address.isEmpty && property.address != property.displayName {
                    Text(property.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if finished {
                    Text("Done")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                } else if isWorking(property) {
                    Text("In progress")
                        .font(.caption.bold())
                        .foregroundStyle(.blue)
                } else if isNext {
                    Text("Next up")
                        .font(.caption.bold())
                        .foregroundStyle(.blue)
                }
                if !finished && property.latitude != nil {
                    Button {
                        MapsLauncher.drive(to: property)
                    } label: {
                        Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond")
                            .font(.caption.bold())
                    }
                    .buttonStyle(.borderless)
                    .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
