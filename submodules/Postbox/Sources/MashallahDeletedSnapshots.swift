import Foundation
import MashallahGates

/// A message as it looked when a deletion asked to remove it, for the SAM-24 anti-delete ghost (OFF by default).
///
/// In memory only: never persisted, empty at every launch, one per process (the app's and an extension's are
/// separate). It keeps what the message carried that the phase-2 render UI can show without the stored message:
/// its id, text, which media it had, and its timestamp. Media bytes are not kept: the resources may already be
/// gone (`_internal_deleteMessages` drops secret-chat resources first), so a ghost renders from this summary.
public struct MashallahDeletedSnapshot {
    public let id: MessageId
    /// `Message.globallyUniqueId`: the render phase can ask by the id it has (`snapshot(globallyUniqueId:)`).
    public let globallyUniqueId: Int64?
    public let text: String
    public let timestamp: Int32
    /// The dynamic type name of each entry of `Message.media` (`String(describing: type(of:))`): Postbox sees
    /// only the `Media` protocol, so the kind is a label for the render phase, not a TelegramCore type.
    public let mediaKinds: [String]
    public let mediaIds: [MediaId]

    public init(id: MessageId, globallyUniqueId: Int64?, text: String, timestamp: Int32, mediaKinds: [String], mediaIds: [MediaId]) {
        self.id = id
        self.globallyUniqueId = globallyUniqueId
        self.text = text
        self.timestamp = timestamp
        self.mediaKinds = mediaKinds
        self.mediaIds = mediaIds
    }
}

/// The deleted-message snapshots taken while `MashallahFeatureGates.antiDelete` is on. In memory only, like the
/// snapshot above. An entry expires `lifetime` seconds after it was recorded, an hour by default: a ghost is a
/// recent-deletion affordance, and the text it keeps must not outlive that. Past `capacity` messages the oldest
/// are dropped, never merged: for a dropped entry the render phase shows no ghost, as before this record existed.
/// Only the Postbox queue touches it (recorded inside transactions, read by the future render fetch), so it takes
/// no lock, like `RecentlyDeletedMessages` and `RecentlyEditedMessages`. Phase-2 render code reading it off-queue
/// MUST add locking first, or the read will data-race the queue writes.
///
/// OFF by default keeps it empty: `record` returns before touching any state when the flag is off, and nothing
/// else in this file reads the flag. Callers also gate before calling, so an off build never even fetches.
public final class MashallahDeletedSnapshots {
    public static let shared = MashallahDeletedSnapshots()

    public static let defaultLifetime: Double = 60.0 * 60.0
    public static let defaultCapacity: Int = 1000

    private struct Entry {
        let snapshot: MashallahDeletedSnapshot
        let time: Double
        let sequence: Int
    }

    let lifetime: Double
    let capacity: Int
    private let now: () -> Double

    private var entries: [MessageId: Entry] = [:]
    private var byGloballyUniqueId: [Int64: MessageId] = [:]
    /// Every recording, oldest first, from `orderStart` on. A message deleted again has a newer recording;
    /// dropping the older one leaves it recorded (`sequence` tells them apart).
    private var order: [(id: MessageId, time: Double, sequence: Int)] = []
    private var orderStart: Int = 0
    private var nextSequence: Int = 0

    /// `now` is a monotonic clock in seconds, the system uptime by default, so a change of the wall clock
    /// neither keeps an entry alive nor drops one early.
    init(lifetime: Double = MashallahDeletedSnapshots.defaultLifetime, capacity: Int = MashallahDeletedSnapshots.defaultCapacity, now: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime }) {
        self.lifetime = lifetime
        self.capacity = max(1, capacity)
        self.now = now
    }

    /// Snapshots `message` as it is now, replacing an earlier snapshot of it. A message fetched but no longer
    /// stored (`getMessage` returns nil) leaves nothing: there is no text to render a ghost from.
    public func record(_ message: Message) {
        guard MashallahFeatureGates.antiDelete else {
            return
        }
        let time = self.now()
        self.prune(at: time)
        let sequence = self.nextSequence
        self.nextSequence += 1
        let snapshot = MashallahDeletedSnapshot(id: message.id, globallyUniqueId: message.globallyUniqueId, text: message.text, timestamp: message.timestamp, mediaKinds: message.media.map({ String(describing: type(of: $0)) }), mediaIds: message.media.compactMap({ $0.id }))
        self.entries[message.id] = Entry(snapshot: snapshot, time: time, sequence: sequence)
        if let globallyUniqueId = message.globallyUniqueId {
            self.byGloballyUniqueId[globallyUniqueId] = message.id
        }
        self.order.append((id: message.id, time: time, sequence: sequence))
        while self.order.count - self.orderStart > self.capacity {
            self.dropOldest()
        }
        self.compact()
    }

    /// The snapshot of `id` recorded less than `lifetime` seconds ago, if the flag was on when it was deleted.
    public func snapshot(for id: MessageId) -> MashallahDeletedSnapshot? {
        guard let entry = self.entries[id] else {
            return nil
        }
        if self.now() - entry.time >= self.lifetime {
            return nil
        }
        return entry.snapshot
    }

    /// The snapshot whose message carried `globallyUniqueId`, recorded less than `lifetime` seconds ago.
    public func snapshot(globallyUniqueId: Int64) -> MashallahDeletedSnapshot? {
        guard let id = self.byGloballyUniqueId[globallyUniqueId] else {
            return nil
        }
        return self.snapshot(for: id)
    }

    private func prune(at time: Double) {
        while self.orderStart < self.order.count && time - self.order[self.orderStart].time >= self.lifetime {
            self.dropOldest()
        }
        self.compact()
    }

    private func dropOldest() {
        let recording = self.order[self.orderStart]
        self.orderStart += 1
        if let entry = self.entries[recording.id], entry.sequence == recording.sequence {
            self.entries.removeValue(forKey: recording.id)
            if let globallyUniqueId = entry.snapshot.globallyUniqueId, self.byGloballyUniqueId[globallyUniqueId] == recording.id {
                self.byGloballyUniqueId.removeValue(forKey: globallyUniqueId)
            }
        }
    }

    private func compact() {
        if self.orderStart > 0 && self.orderStart * 2 >= self.order.count {
            self.order.removeFirst(self.orderStart)
            self.orderStart = 0
        }
    }
}
