import Foundation
import SwiftData

/// The ordered list of properties the owner has lined up for one driver.
@Model
final class DriverQueue {
    var uuid: UUID?
    var driverUID: String
    var driverName: String
    var stormID: String?
    var propertyIDs: [String]
    var updatedAt: Date

    init(driverUID: String, driverName: String, stormID: String?, propertyIDs: [String]) {
        self.uuid = UUID()
        self.driverUID = driverUID
        self.driverName = driverName
        self.stormID = stormID
        self.propertyIDs = propertyIDs
        self.updatedAt = Date()
    }
}

enum QueueActions {
    /// A driver's queue (the newest one, if there happen to be duplicates).
    static func queue(for driverUID: String, in queues: [DriverQueue]) -> DriverQueue? {
        queues
            .filter { $0.driverUID == driverUID }
            .max { $0.updatedAt < $1.updatedAt }
    }

    /// The properties in a queue, in the owner's order. Properties that no longer exist are skipped.
    static func properties(in queue: DriverQueue, from all: [Property]) -> [Property] {
        var byID: [String: Property] = [:]
        for property in all {
            if let id = property.uuid?.uuidString {
                byID[id] = property
            }
        }
        return queue.propertyIDs.compactMap { byID[$0] }
    }

    /// A queue made during a storm belongs to that storm. One made with no storm running waits for the next one.
    static func applies(_ queue: DriverQueue, to storm: Storm?) -> Bool {
        guard let id = queue.stormID else { return true }
        guard let storm = storm, let uuid = storm.uuid else { return false }
        return id == uuid.uuidString
    }

    static func setQueue(driverUID: String,
                         driverName: String,
                         propertyIDs: [String],
                         stormID: String?,
                         in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<DriverQueue>())) ?? []
        let mine = all.filter { $0.driverUID == driverUID }
        if let newest = mine.max(by: { $0.updatedAt < $1.updatedAt }) {
            newest.driverName = driverName
            newest.stormID = stormID
            newest.propertyIDs = propertyIDs
            newest.updatedAt = Date()
            for extra in mine where extra !== newest {
                context.delete(extra)
            }
        } else {
            context.insert(DriverQueue(
                driverUID: driverUID,
                driverName: driverName,
                stormID: stormID,
                propertyIDs: propertyIDs
            ))
        }
        try? context.save()
    }

    /// The owner's phone tidies up queues that belonged to a storm that has ended.
    static func removeStale(in context: ModelContext) {
        let storms = (try? context.fetch(FetchDescriptor<Storm>())) ?? []
        let ended = Set(storms.filter { !$0.isActive }.compactMap { $0.uuid?.uuidString })
        var changed = false
        for queue in (try? context.fetch(FetchDescriptor<DriverQueue>())) ?? [] {
            if let id = queue.stormID, ended.contains(id) {
                context.delete(queue)
                changed = true
            }
        }
        if changed {
            try? context.save()
        }
    }
}
