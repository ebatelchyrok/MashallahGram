import Foundation
import MashallahGates

/// The edits the update replay received in the last few minutes. In memory only: never persisted, empty at every
/// launch, one per Postbox and so per process (the app's and an extension's are separate).
///
/// A fetch that was asked before an edit and answered after it brings the message with its old content: the server's
/// answer predates the edit. Storing it would undo the edit, which the replay applied to the stored message or, with
/// none stored, had nothing to apply to. TelegramCore's fetches therefore store the recorded edit in place of an answer
/// message edited since their request went out (`Transaction.recentMessageEdit`; the edit counterpart of
/// RecentlyDeletedMessages, owner decision 2026-10-25).
///
/// It keeps each message's latest edit, as the edit carried it. An entry expires `lifetime` seconds after it was
/// recorded, by default the deletion record's: a fetch stores no answer older than that (TelegramCore's
/// `FetchedAnswerAge`), so it finds every edit its answer can predate. Past `capacity` messages the oldest are
/// dropped: for a dropped entry a fetch stores its answer, as before this record existed. Only the Postbox queue
/// touches it (inside transactions), so it takes no lock. Phase-2 history UI reading versions off-queue MUST add
/// locking first, or the read will data-race the queue writes.
///
/// SAM-25 anti-edit version history (OFF by default): when `MashallahFeatureGates.antiEdit` is on, the replay
/// records here each version an edit overwrites, keeping the last few snapshots per message id for the phase-2
/// render UI. In memory only and expiring after `lifetime`, like the edit record above. OFF keeps it empty:
/// `recordVersion` returns before touching any state, and nothing else in this file reads the flag.
final class RecentlyEditedMessages {
    static let defaultCapacity: Int = 1000
    static let defaultVersionCapacity: Int = 5

    private struct Entry {
        let message: StoreMessage
        let time: Double
        let sequence: Int
    }

    private struct VersionEntry {
        // Message (not StoreMessage): the replay's update closure hands us the
        // rendered previous version, which is also what a history UI will show.
        let message: Message
        let time: Double
        let sequence: Int
    }

    let lifetime: Double
    let capacity: Int
    private let now: () -> Double

    private var entries: [MessageId: Entry] = [:]
    /// Every recording, oldest first, from `orderStart` on. A message edited again has a newer recording; dropping
    /// the older one leaves it recorded (`sequence` tells them apart).
    private var order: [(id: MessageId, time: Double, sequence: Int)] = []
    private var orderStart: Int = 0
    private var nextSequence: Int = 0

    private var versions: [MessageId: [VersionEntry]] = [:]
    /// Every version recording, oldest first, from `versionOrderStart` on. A message edited again appends another
    /// snapshot; dropping the older recording removes that message's oldest snapshot (`sequence` tells them apart,
    /// as with `order` above: a per-message trim leaves a stale recording behind).
    private var versionOrder: [(id: MessageId, time: Double, sequence: Int)] = []
    private var versionOrderStart: Int = 0

    /// `now` is a monotonic clock in seconds, the system uptime by default, so a change of the wall clock neither
    /// keeps an entry alive nor drops one early.
    init(lifetime: Double = RecentlyDeletedMessages.defaultLifetime, capacity: Int = RecentlyEditedMessages.defaultCapacity, now: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime }) {
        self.lifetime = lifetime
        self.capacity = max(1, capacity)
        self.now = now
    }

    /// Records `message`, an edited message as its edit carried it, replacing an earlier edit of it. A message without
    /// an id (`.Partial`) is not recorded.
    func add(_ message: StoreMessage) {
        guard case let .Id(id) = message.id else {
            return
        }
        let time = self.now()
        self.prune(at: time)
        let sequence = self.nextSequence
        self.nextSequence += 1
        self.entries[id] = Entry(message: message, time: time, sequence: sequence)
        self.order.append((id: id, time: time, sequence: sequence))
        while self.order.count - self.orderStart > self.capacity {
            self.dropOldest()
        }
        self.compact()
    }

    /// The latest edit of `id`, when it was recorded at or after `since` (on this record's clock) and less than
    /// `lifetime` seconds ago. An edit recorded before a fetch went out is in the fetch's answer.
    func edit(of id: MessageId, since: Double) -> StoreMessage? {
        guard let entry = self.entries[id] else {
            return nil
        }
        if self.now() - entry.time >= self.lifetime || entry.time < since {
            return nil
        }
        return entry.message
    }

    /// Records `message`, the version an edit is about to overwrite, for the anti-edit history (SAM-25). Only
    /// when `MashallahFeatureGates.antiEdit` is on (OFF by default): OFF returns before touching any state, so
    /// the default build behaves as if this record did not exist. `Message.id` is always concrete (unlike
    /// `StoreMessage`'s `.Partial`). Keeps the last `defaultVersionCapacity` snapshots of each message; a snapshot
    /// expires `lifetime` seconds after it was recorded. Past `capacity` snapshots altogether the oldest are
    /// dropped: for a dropped snapshot the history simply starts later.
    func recordVersion(_ message: Message) {
        guard MashallahFeatureGates.antiEdit else {
            return
        }
        let id = message.id
        let time = self.now()
        self.pruneVersions(at: time)
        let sequence = self.nextSequence
        self.nextSequence += 1
        var list = self.versions[id] ?? []
        list.append(VersionEntry(message: message, time: time, sequence: sequence))
        if list.count > RecentlyEditedMessages.defaultVersionCapacity {
            list.removeFirst(list.count - RecentlyEditedMessages.defaultVersionCapacity)
        }
        self.versions[id] = list
        self.versionOrder.append((id: id, time: time, sequence: sequence))
        while self.versionOrder.count - self.versionOrderStart > self.capacity {
            self.dropOldestVersion()
        }
        self.compactVersions()
    }

    /// The recorded previous versions of `id`, oldest first, that have not expired. Empty when the anti-edit
    /// history is off (nothing is ever recorded) or when no version of `id` was recorded.
    func versions(of id: MessageId) -> [Message] {
        guard let list = self.versions[id] else {
            return []
        }
        let time = self.now()
        return list.filter({ time - $0.time < self.lifetime }).map({ $0.message })
    }

    private func pruneVersions(at time: Double) {
        while self.versionOrderStart < self.versionOrder.count && time - self.versionOrder[self.versionOrderStart].time >= self.lifetime {
            self.dropOldestVersion()
        }
        self.compactVersions()
    }

    private func dropOldestVersion() {
        let recording = self.versionOrder[self.versionOrderStart]
        self.versionOrderStart += 1
        if var list = self.versions[recording.id], list.first?.sequence == recording.sequence {
            list.removeFirst()
            if list.isEmpty {
                self.versions.removeValue(forKey: recording.id)
            } else {
                self.versions[recording.id] = list
            }
        }
    }

    private func compactVersions() {
        if self.versionOrderStart > 0 && self.versionOrderStart * 2 >= self.versionOrder.count {
            self.versionOrder.removeFirst(self.versionOrderStart)
            self.versionOrderStart = 0
        }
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
        if self.entries[recording.id]?.sequence == recording.sequence {
            self.entries.removeValue(forKey: recording.id)
        }
    }

    private func compact() {
        if self.orderStart > 0 && self.orderStart * 2 >= self.order.count {
            self.order.removeFirst(self.orderStart)
            self.orderStart = 0
        }
    }
}
