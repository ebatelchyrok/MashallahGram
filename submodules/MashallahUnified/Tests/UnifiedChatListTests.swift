import XCTest
@testable import MashallahUnified

final class UnifiedChatListTests: XCTestCase {
    private func chat(_ account: Int64, _ peer: Int64, _ time: Int32?, unread: Int32 = 0, muted: Bool = false) -> UnifiedChatSummary {
        return UnifiedChatSummary(key: UnifiedChatKey(accountId: account, peerId: peer), topMessageTimestamp: time, unreadCount: unread, isMuted: muted)
    }

    func testSortsByTimeAcrossAccounts() {
        let a = [chat(1, 10, 100), chat(1, 11, 300)]
        let b = [chat(2, 10, 200)]
        let merged = UnifiedChatList.merge(lists: [a, b])
        XCTAssertEqual(merged.map { $0.key }, [
            UnifiedChatKey(accountId: 1, peerId: 11),
            UnifiedChatKey(accountId: 2, peerId: 10),
            UnifiedChatKey(accountId: 1, peerId: 10)
        ])
    }

    func testSamePeerOnTwoAccountsStaysTwoRows() {
        let merged = UnifiedChatList.merge(lists: [[chat(1, 5, 10)], [chat(2, 5, 20)]])
        XCTAssertEqual(merged.count, 2)
    }

    func testOrderDoesNotDependOnListOrder() {
        let a = [chat(1, 1, 50), chat(1, 2, 50)]
        let b = [chat(2, 1, 50), chat(2, 2, nil)]
        XCTAssertEqual(UnifiedChatList.merge(lists: [a, b]), UnifiedChatList.merge(lists: [b, a]))
    }

    func testChatsWithoutMessagesGoLast() {
        let merged = UnifiedChatList.merge(lists: [[chat(1, 1, nil), chat(1, 2, 5)]])
        XCTAssertEqual(merged.map { $0.key.peerId }, [2, 1])
    }

    func testPinsComeFirstInPinOrderAndMissingPinsAreIgnored() {
        let lists = [[chat(1, 1, 100), chat(1, 2, 200)], [chat(2, 3, 300)]]
        let pins = [UnifiedChatKey(accountId: 1, peerId: 1), UnifiedChatKey(accountId: 9, peerId: 9), UnifiedChatKey(accountId: 2, peerId: 3)]
        let merged = UnifiedChatList.merge(lists: lists, pinned: pins)
        XCTAssertEqual(merged.map { $0.key }, [
            UnifiedChatKey(accountId: 1, peerId: 1),
            UnifiedChatKey(accountId: 2, peerId: 3),
            UnifiedChatKey(accountId: 1, peerId: 2)
        ])
    }

    func testDuplicateKeyKeepsFirstOccurrence() {
        let merged = UnifiedChatList.merge(lists: [[chat(1, 1, 10)], [chat(1, 1, 99)]])
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].topMessageTimestamp, 10)
    }

    func testLimit() {
        let merged = UnifiedChatList.merge(lists: [[chat(1, 1, 1), chat(1, 2, 2), chat(1, 3, 3)]], limit: 2)
        XCTAssertEqual(merged.map { $0.key.peerId }, [3, 2])
        XCTAssertEqual(UnifiedChatList.merge(lists: [[chat(1, 1, 1)]], limit: 0), [])
    }

    func testUnreadTotal() {
        let chats = [chat(1, 1, 1, unread: 3), chat(2, 1, 1, unread: 4, muted: true), chat(2, 2, 1, unread: -5)]
        XCTAssertEqual(UnifiedChatList.unreadTotal(chats), 3)
        XCTAssertEqual(UnifiedChatList.unreadTotal(chats, includeMuted: true), 7)
    }

    func testSettingPinned() {
        let k1 = UnifiedChatKey(accountId: 1, peerId: 1)
        let k2 = UnifiedChatKey(accountId: 1, peerId: 2)
        var pins = UnifiedChatList.settingPinned([], key: k1, isPinned: true)
        pins = UnifiedChatList.settingPinned(pins, key: k2, isPinned: true)
        XCTAssertEqual(pins, [k2, k1])
        pins = UnifiedChatList.settingPinned(pins, key: k1, isPinned: true)
        XCTAssertEqual(pins, [k1, k2])
        XCTAssertEqual(UnifiedChatList.settingPinned(pins, key: k1, isPinned: false), [k2])
    }
}
