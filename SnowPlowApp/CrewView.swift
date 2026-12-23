import SwiftUI
import SwiftData

/// The owner's view of the crew: who is on the clock, what they are doing, and what is lined up for them.
/// Everything here comes from what each driver's phone has synced. Nobody's live location is shown.
struct CrewView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AuthService.self) private var auth
    @Query(sort: \Storm.startedAt, order: .reverse) private var storms: [Storm]
    @Query private var properties: [Property]
    @Query private var queues: [DriverQueue]
    @State private var now = Date()

    private var activeStorm: Storm? {
        storms.first { $0.isActive }
    }

    private var shownStorm: Storm? {
        activeStorm ?? storms.first
    }

    private struct Snapshot {
        let clockedInSince: Date?
        let atProperty: String?
        let atSince: Date?
        let jobs: Int
        let lastJob: String?
        let lastJobTime: Date?
        let seconds: TimeInterval
        let queueTotal: Int
        let queueDone: Int
    }

    private func displayName(_ member: TeamMember) -> String {
        member.name.isEmpty ? member.email : member.name
    }

    private func timeText(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    private func snapshot(for member: TeamMember, in storm: Storm) -> Snapshot {
        let shifts = storm.shifts.filter { $0.driverUID == member.id }

        // Jobs only carry the name a driver typed in Settings, so match on every name this person has clocked in under.
        var names = Set(shifts.map { $0.driverName })
        if !member.name.isEmpty {
            names.insert(member.name)
        }
        let records = storm.records.filter { names.contains($0.driverName) }

        let openShift = shifts.filter { $0.endedAt == nil }.max { $0.startedAt < $1.startedAt }
        let finished = records.filter { $0.isFinished }
        let lastDone = finished.max { $0.completedAt < $1.completedAt }
        let working = records
            .filter { !$0.isFinished }
            .max { ($0.arrivedAt ?? $0.completedAt) < ($1.arrivedAt ?? $1.completedAt) }

        var seconds = 0.0
        for shift in shifts {
            let end = shift.endedAt ?? storm.endedAt ?? now
            seconds += max(0, end.timeIntervalSince(shift.startedAt))
        }

        var total = 0
        var done = 0
        if let queue = QueueActions.queue(for: member.id, in: queues),
           QueueActions.applies(queue, to: storm) {
            let items = QueueActions.properties(in: queue, from: properties)
            total = items.count
            done = items.filter { $0.isDone(in: storm) }.count
        }

        return Snapshot(
            clockedInSince: openShift?.startedAt,
            atProperty: working?.property?.displayName,
            atSince: working.map { $0.arrivedAt ?? $0.completedAt },
            jobs: finished.count,
            lastJob: lastDone?.property?.displayName,
            lastJobTime: lastDone?.completedAt,
            seconds: seconds,
            queueTotal: total,
            queueDone: done
        )
    }

    private func detail(_ s: Snapshot) -> String {
        var parts: [String] = ["\(s.jobs) \(s.jobs == 1 ? "job" : "jobs")"]
        if let last = s.lastJob, let time = s.lastJobTime {
            parts.append("last: \(last) at \(timeText(time))")
        }
        parts.append(HoursFormat.text(s.seconds) + " worked")
        return parts.joined(separator: ", ")
    }

    private func dotColor(_ s: Snapshot) -> Color {
        if s.clockedInSince != nil && s.atProperty != nil {
            return .blue
        }
        return s.clockedInSince != nil ? .green : .gray
    }

    // MARK: - Screen

    var body: some View {
        List {
            if let storm = shownStorm {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(storm.name)
                            .font(.headline)
                        Text(storm.isActive ? "Storm in progress" : "Last storm (ended)")
                            .font(.subheadline)
                            .foregroundStyle(storm.isActive ? Color.green : Color.secondary)
                    }
                }

                Section {
                    if auth.members.isEmpty {
                        Text("No team members to show yet. Invite drivers from Settings, under Team and account.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(auth.members) { member in
                        NavigationLink {
                            DriverDetailView(member: member)
                        } label: {
                            row(for: member, storm: storm)
                        }
                    }
                } header: {
                    Text("Crew")
                } footer: {
                    Text("Statuses come from what each driver's phone has synced, so a driver without signal shows up when their phone catches up. The app doesn't show anyone's live location.")
                }
            } else {
                Section {
                    Text("No storms yet. Statuses appear once a storm has been started.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Crew")
        .task {
            await auth.loadMembers()
            QueueActions.removeStale(in: modelContext)
        }
        .refreshable {
            await auth.loadMembers()
        }
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { date in
            now = date
        }
    }

    @ViewBuilder
    private func statusLine(_ s: Snapshot) -> some View {
        if let since = s.clockedInSince, let place = s.atProperty, let atSince = s.atSince {
            Text("At \(place) since \(timeText(atSince)) (clocked in \(timeText(since)))")
                .font(.subheadline)
                .foregroundStyle(.blue)
        } else if let since = s.clockedInSince {
            Text("Clocked in since \(timeText(since))")
                .font(.subheadline)
                .foregroundStyle(.green)
        } else {
            Text("Off the clock")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func row(for member: TeamMember, storm: Storm) -> some View {
        let s = snapshot(for: member, in: storm)
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(dotColor(s))
                .frame(width: 14, height: 14)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(displayName(member))
                        .font(.headline)
                    if member.role == "owner" {
                        Text("Owner")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                statusLine(s)
                Text(detail(s))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if s.queueTotal > 0 {
                    Text("Queue: \(s.queueDone) of \(s.queueTotal) done")
                        .font(.caption.bold())
                        .foregroundStyle(.blue)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// One driver: what is lined up for them, with a way to add, reorder, and remove stops.
struct DriverDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Storm.startedAt, order: .reverse) private var storms: [Storm]
    @Query private var properties: [Property]
    @Query private var queues: [DriverQueue]
    let member: TeamMember
    @State private var showingPicker = false

    private var activeStorm: Storm? {
        storms.first { $0.isActive }
    }

    private var name: String {
        member.name.isEmpty ? member.email : member.name
    }

    private var queue: DriverQueue? {
        QueueActions.queue(for: member.id, in: queues)
    }

    private var queuedProperties: [Property] {
        guard let queue = queue, QueueActions.applies(queue, to: activeStorm) else { return [] }
        return QueueActions.properties(in: queue, from: properties)
    }

    private var currentIDs: [String] {
        queuedProperties.compactMap { $0.uuid?.uuidString }
    }

    private var candidates: [Property] {
        let queued = Set(currentIDs)
        return properties
            .filter { property in
                guard let id = property.uuid?.uuidString else { return false }
                if queued.contains(id) { return false }
                if let storm = activeStorm, property.isDone(in: storm) { return false }
                return true
            }
            .sorted { first, second in
                if first.isPriorityFlag != second.isPriorityFlag {
                    return first.isPriorityFlag
                }
                return first.displayName < second.displayName
            }
    }

    private func save(_ ids: [String]) {
        QueueActions.setQueue(
            driverUID: member.id,
            driverName: name,
            propertyIDs: ids,
            stormID: activeStorm?.uuid?.uuidString,
            in: modelContext
        )
    }

    var body: some View {
        List {
            Section {
                if queuedProperties.isEmpty {
                    Text("Nothing is lined up for \(name). Add properties here, or send a truck's route from the Route planner.")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(queuedProperties.enumerated()), id: \.element.id) { index, property in
                    queueRow(index: index, property: property)
                }
                .onMove { source, destination in
                    var ids = currentIDs
                    ids.move(fromOffsets: source, toOffset: destination)
                    save(ids)
                }
                .onDelete { offsets in
                    var ids = currentIDs
                    ids.remove(atOffsets: offsets)
                    save(ids)
                }

                Button {
                    showingPicker = true
                } label: {
                    Label("Add properties", systemImage: "plus.circle")
                }

                if !queuedProperties.isEmpty {
                    Button("Clear the queue", role: .destructive) {
                        save([])
                    }
                }
            } header: {
                Text("Queue for \(name)")
            } footer: {
                Text("The driver sees this on their Home screen once their phone syncs. It's a suggested order, and they can still do jobs in any order. Tap Edit to reorder, and swipe to remove.")
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            EditButton()
        }
        .sheet(isPresented: $showingPicker) {
            QueuePickerSheet(candidates: candidates) { ids in
                save(currentIDs + ids)
            }
        }
    }

    @ViewBuilder
    private func queueRow(index: Int, property: Property) -> some View {
        let finished = activeStorm.map { property.isDone(in: $0) } ?? false
        let working = activeStorm.map { property.isInProgress(in: $0) } ?? false
        HStack(spacing: 12) {
            Text("\(index + 1)")
                .font(.headline)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if property.isPriorityFlag {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.orange)
                    }
                    Text(property.displayName)
                        .font(.headline)
                }
                if !property.address.isEmpty && property.address != property.displayName {
                    Text(property.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if finished {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else if working {
                Image(systemName: "clock.fill")
                    .foregroundStyle(.blue)
            }
        }
    }
}

struct QueuePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let candidates: [Property]
    let onAdd: ([String]) -> Void
    @State private var selected: Set<PersistentIdentifier> = []

    var body: some View {
        NavigationStack {
            List {
                if candidates.isEmpty {
                    Text("Every unfinished property is already in this queue.")
                        .foregroundStyle(.secondary)
                }
                ForEach(candidates) { property in
                    Button {
                        toggle(property)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: selected.contains(property.persistentModelID) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selected.contains(property.persistentModelID) ? Color.blue : Color.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    if property.isPriorityFlag {
                                        Image(systemName: "star.fill")
                                            .foregroundStyle(.orange)
                                    }
                                    Text(property.displayName)
                                        .foregroundStyle(.primary)
                                }
                                if !property.address.isEmpty && property.address != property.displayName {
                                    Text(property.address)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add to queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add \(selected.count)") {
                        let ids = candidates
                            .filter { selected.contains($0.persistentModelID) }
                            .compactMap { $0.uuid?.uuidString }
                        onAdd(ids)
                        dismiss()
                    }
                    .disabled(selected.isEmpty)
                }
            }
        }
    }

    private func toggle(_ property: Property) {
        let id = property.persistentModelID
        if selected.contains(id) {
            selected.remove(id)
        } else {
            selected.insert(id)
        }
    }
}
