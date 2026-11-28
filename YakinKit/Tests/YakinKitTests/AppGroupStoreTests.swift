import Foundation
import Testing
@testable import YakinKit

@Suite struct AppGroupStoreTests {
    let root: URL
    let store: AppGroupStore

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AppGroupStoreTests-\(UUID().uuidString)", isDirectory: true)
        store = AppGroupStore(rootURL: root)
    }

    @Test func missingSnapshotIsNil() throws {
        #expect(try store.loadSnapshot() == nil)
    }

    @Test func savesAndLoadsSnapshot() throws {
        let snapshot = SampleData.pairedSnapshot()
        try store.saveSnapshot(snapshot)
        let loaded = try #require(try store.loadSnapshot())
        #expect(loaded.partner == snapshot.partner)
        #expect(loaded.latestPartnerPost?.caption == snapshot.latestPartnerPost?.caption)
    }

    @Test func overwritesExistingSnapshot() throws {
        try store.saveSnapshot(SampleData.waitingSnapshot)
        try store.saveSnapshot(SampleData.pairedSnapshot())
        #expect(try store.loadSnapshot()?.pairing == .paired)
    }

    @Test func corruptSnapshotThrows() throws {
        try FileManager.default.createDirectory(at: store.widgetDirectory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.snapshotURL)
        #expect(throws: (any Error).self) { try store.loadSnapshot() }
    }

    @Test func snapshotFromNewerSchemaIsIgnored() throws {
        try FileManager.default.createDirectory(at: store.widgetDirectory, withIntermediateDirectories: true)
        let json = #"{"schemaVersion":99,"generatedAt":"2025-01-01T00:00:00Z","pairing":"paired"}"#
        try Data(json.utf8).write(to: store.snapshotURL)
        #expect(try store.loadSnapshot() == nil)
    }

    @Test func updateStartsFromEmptyAndPersists() throws {
        let result = try store.updateSnapshot { $0.pairing = .waitingForPartner }
        #expect(result.pairing == .waitingForPartner)
        #expect(try store.loadSnapshot()?.pairing == .waitingForPartner)
        try store.updateSnapshot { $0.partner = SampleData.partner; $0.pairing = .paired }
        let loaded = try #require(try store.loadSnapshot())
        #expect(loaded.pairing == .paired && loaded.partner == SampleData.partner)
    }

    @Test func storesThumbnailAndResolvesURL() throws {
        let postID = UUID()
        let name = try store.saveThumbnail(Data([0xFF, 0xD8, 0xFF]), postID: postID)
        #expect(name == "\(postID.uuidString.lowercased()).jpg")
        let url = try #require(store.existingThumbnailURL(fileName: name))
        #expect(try Data(contentsOf: url) == Data([0xFF, 0xD8, 0xFF]))
        #expect(store.existingThumbnailURL(fileName: "missing.jpg") == nil)
    }

    @Test(arguments: ["../secret.jpg", "a/b.jpg", ".hidden", "", "naïve.jpg", String(repeating: "a", count: 200)])
    func rejectsUnsafeThumbnailNames(_ name: String) {
        #expect(throws: AppGroupStore.StoreError.invalidFileName(name)) { try store.thumbnailURL(fileName: name) }
        #expect(store.existingThumbnailURL(fileName: name) == nil)
    }

    @Test func savingSnapshotPrunesOldUnreferencedThumbnails() throws {
        var names: [String] = []
        for index in 0..<6 {
            let name = try store.saveThumbnail(Data([UInt8(index)]), postID: UUID())
            // Distinct modification dates so "newest" is well defined.
            let url = try store.thumbnailURL(fileName: name)
            try FileManager.default.setAttributes(
                [.modificationDate: Date(timeIntervalSince1970: TimeInterval(1_000 * (index + 1)))],
                ofItemAtPath: url.path
            )
            names.append(name)
        }
        // Reference the oldest one; it must survive along with the 3 newest spares.
        let referenced = names[0]
        try store.saveSnapshot(SampleData.pairedSnapshot(latestPartnerPost: SampleData.photoPost(thumbnailFileName: referenced)))

        let remaining = Set(try FileManager.default.contentsOfDirectory(atPath: store.thumbnailsDirectory.path))
        #expect(remaining == Set([referenced, names[3], names[4], names[5]]))
    }

    @Test func removeAllClearsEverything() throws {
        try store.saveSnapshot(SampleData.pairedSnapshot())
        try store.saveThumbnail(Data([1]), postID: UUID())
        try store.removeAll()
        #expect(try store.loadSnapshot() == nil)
        #expect(!FileManager.default.fileExists(atPath: store.widgetDirectory.path))
        try store.removeAll() // idempotent
    }
}
