import Foundation

/// Identity of a chat in the unified list: the same peer can exist under several accounts, so the
/// account is part of the key. Raw `Int64`s keep this module free of Postbox/TelegramCore.
public struct UnifiedChatKey: Hashable, Codable {
    public var accountId: Int64
    public var peerId: Int64

    public init(accountId: Int64, peerId: Int64) {
        self.accountId = accountId
        self.peerId = peerId
    }
}

/// What the merge needs to know about one chat row, taken from one account's chat list.
public struct UnifiedChatSummary: Equatable {
    public var key: UnifiedChatKey
    /// Timestamp of the top message; `nil` for a chat without messages (sorted last).
    public var topMessageTimestamp: Int32?
    public var unreadCount: Int32
    public var isMuted: Bool

    public init(key: UnifiedChatKey, topMessageTimestamp: Int32?, unreadCount: Int32 = 0, isMuted: Bool = false) {
        self.key = key
        self.topMessageTimestamp = topMessageTimestamp
        self.unreadCount = unreadCount
        self.isMuted = isMuted
    }
}

public enum UnifiedChatList {
    /// Merges the chat lists of several accounts into one.
    ///
    /// - `pinned`: local unified pins in display order; pinned chats come first, in that order.
    ///   A pin whose chat is not in `lists` is ignored.
    /// - The rest is sorted by top message time, newest first. Ties break by account id, then peer id,
    ///   so the order never depends on the order of `lists`.
    /// - A key that appears twice keeps its first occurrence.
    /// - `limit` cuts the merged list (pins count toward it); `nil` keeps everything.
    public static func merge(lists: [[UnifiedChatSummary]], pinned: [UnifiedChatKey] = [], limit: Int? = nil) -> [UnifiedChatSummary] {
        var byKey: [UnifiedChatKey: UnifiedChatSummary] = [:]
        for list in lists {
            for summary in list where byKey[summary.key] == nil {
                byKey[summary.key] = summary
            }
        }

        var result: [UnifiedChatSummary] = []
        var used = Set<UnifiedChatKey>()
        for key in pinned {
            if !used.contains(key), let summary = byKey[key] {
                used.insert(key)
                result.append(summary)
            }
        }

        let rest = byKey.values.filter { !used.contains($0.key) }.sorted(by: isOrderedBefore)
        result.append(contentsOf: rest)

        if let limit = limit {
            return Array(result.prefix(max(0, limit)))
        }
        return result
    }

    static func isOrderedBefore(_ lhs: UnifiedChatSummary, _ rhs: UnifiedChatSummary) -> Bool {
        switch (lhs.topMessageTimestamp, rhs.topMessageTimestamp) {
        case let (l?, r?) where l != r:
            return l > r
        case (nil, .some):
            return false
        case (.some, nil):
            return true
        default:
            if lhs.key.accountId != rhs.key.accountId {
                return lhs.key.accountId < rhs.key.accountId
            }
            return lhs.key.peerId < rhs.key.peerId
        }
    }

    /// Total unread count for the unified entry; muted chats are left out unless `includeMuted`.
    public static func unreadTotal(_ chats: [UnifiedChatSummary], includeMuted: Bool = false) -> Int64 {
        var total: Int64 = 0
        for chat in chats where includeMuted || !chat.isMuted {
            total += Int64(max(0, chat.unreadCount))
        }
        return total
    }

    /// Moves `key` to the front of the pins, or removes it; returns the new pin list.
    public static func settingPinned(_ pinned: [UnifiedChatKey], key: UnifiedChatKey, isPinned: Bool) -> [UnifiedChatKey] {
        var result = pinned.filter { $0 != key }
        if isPinned {
            result.insert(key, at: 0)
        }
        return result
    }
}
