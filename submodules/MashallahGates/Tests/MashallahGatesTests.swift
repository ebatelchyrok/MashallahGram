import Foundation
import XCTest
import MashallahGates

/// Host-verifiable flag latch behavior (macOS):
/// `./build-input/bazel-9.2.0-darwin-arm64 test //submodules/MashallahGates:MashallahGatesTests`
final class MashallahGatesTests: XCTestCase {
    override func setUp() {
        MashallahFeatureGates.update(from: nil)
    }

    func testDefaultsOff() {
        XCTAssertFalse(MashallahFeatureGates.ghostMode)
        XCTAssertFalse(MashallahFeatureGates.antiDelete)
        XCTAssertFalse(MashallahFeatureGates.antiEdit)
        XCTAssertFalse(MashallahFeatureGates.localCosmetic)
        XCTAssertFalse(MashallahFeatureGates.exteraForward)
        XCTAssertFalse(MashallahFeatureGates.exteraTranslator)
        XCTAssertFalse(MashallahFeatureGates.exteraFilters)
        XCTAssertFalse(MashallahFeatureGates.channelReader)
        XCTAssertFalse(MashallahFeatureGates.unifiedAccount)
    }

    func testUnifiedAccountRoundTrip() throws {
        MashallahFeatureGates.update(from: MashallahFeatureFlags(unifiedAccount: true))
        XCTAssertTrue(MashallahFeatureGates.unifiedAccount)
        let old = try JSONDecoder().decode(MashallahFeatureFlags.self, from: Data("{\"ghostMode\":true}".utf8))
        XCTAssertFalse(old.unifiedAccount)
        XCTAssertTrue(old.ghostMode)
    }

    func testChannelReaderRoundTrip() throws {
        MashallahFeatureGates.update(from: MashallahFeatureFlags(channelReader: true))
        XCTAssertTrue(MashallahFeatureGates.channelReader)
        let old = try JSONDecoder().decode(MashallahFeatureFlags.self, from: Data("{\"ghostMode\":true}".utf8))
        XCTAssertFalse(old.channelReader)
        XCTAssertTrue(old.ghostMode)
    }

    func testUpdateApplies() {
        MashallahFeatureGates.update(from: MashallahFeatureFlags(ghostMode: true, antiDelete: true))
        XCTAssertTrue(MashallahFeatureGates.ghostMode)
        XCTAssertTrue(MashallahFeatureGates.antiDelete)
        XCTAssertFalse(MashallahFeatureGates.antiEdit)
    }

    func testResetToDefaults() {
        MashallahFeatureGates.update(from: MashallahFeatureFlags(ghostMode: true))
        MashallahFeatureGates.update(from: nil)
        XCTAssertFalse(MashallahFeatureGates.ghostMode)
    }

    func testCodableRoundTrip() throws {
        let flags = MashallahFeatureFlags(ghostMode: true, exteraTranslator: true)
        let data = try JSONEncoder().encode(flags)
        // Old stored payloads without the key decode to nil (backward compat).
        let decoded = try JSONDecoder().decode(MashallahFeatureFlags?.self, from: data)
        XCTAssertEqual(decoded?.ghostMode, true)
        XCTAssertEqual(try JSONDecoder().decode(MashallahFeatureFlags?.self, from: Data("null".utf8)), nil)
    }

    func testGhostPartsFollowMasterAndOption() {
        MashallahFeatureGates.update(from: MashallahFeatureFlags(ghostMode: false))
        XCTAssertFalse(MashallahFeatureGates.ghostBlocksRead)
        MashallahFeatureGates.update(from: MashallahFeatureFlags(ghostMode: true))
        XCTAssertTrue(MashallahFeatureGates.ghostBlocksRead)
        XCTAssertTrue(MashallahFeatureGates.ghostBlocksOnline)
        XCTAssertFalse(MashallahFeatureGates.ghostSilentSend)
        var flags = MashallahFeatureFlags(ghostMode: true)
        flags.set(.ghostRead, false)
        flags.set(.ghostSilentSend, true)
        MashallahFeatureGates.update(from: flags)
        XCTAssertFalse(MashallahFeatureGates.ghostBlocksRead)
        XCTAssertTrue(MashallahFeatureGates.ghostBlocksTyping)
        XCTAssertTrue(MashallahFeatureGates.ghostSilentSend)
    }

    func testOptionsDecodeFromOldBlob() throws {
        let old = Data("{\"ghostMode\":true}".utf8)
        let decoded = try JSONDecoder().decode(MashallahFeatureFlags.self, from: old)
        XCTAssertTrue(decoded.ghostMode)
        XCTAssertTrue(decoded.value(.ghostRead))
        XCTAssertFalse(decoded.value(.ghostSilentSend))
    }
}
