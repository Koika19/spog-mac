import XCTest

@testable import SpogMacCore

final class AtmosphereMixTests: XCTestCase {
    func testNormalizationClampsAndDeduplicates() {
        let mix = AtmosphereMix(
            name: "   Мой фокус   ",
            layers: [
                AtmosphereLayer(kind: .rain, volume: 4),
                AtmosphereLayer(kind: .rain, volume: 0.2),
                AtmosphereLayer(kind: nil, localName: "x", bookmark: nil, volume: 0.5),
                AtmosphereLayer(kind: .ocean, volume: -1),
                AtmosphereLayer(kind: .fire, volume: 0.5),
                AtmosphereLayer(kind: .wind, volume: 0.5),
                AtmosphereLayer(kind: .cafe, volume: 0.5),
                AtmosphereLayer(kind: .night, volume: 0.5)
            ],
            sleepMinutes: 10_000
        )
        let normalized = mix.normalized()
        XCTAssertEqual(normalized.name, "Мой фокус")
        XCTAssertEqual(normalized.layers.count, AtmosphereMix.maxLayers)
        XCTAssertEqual(normalized.layers.map(\.kind), [.rain, .ocean, .fire, .wind])
        XCTAssertEqual(normalized.layers[0].volume, 1)
        XCTAssertEqual(normalized.layers[1].volume, 0)
        XCTAssertEqual(normalized.sleepMinutes, AtmosphereMix.maxSleepMinutes)
        XCTAssertEqual(normalized.primaryKind, .rain)
        XCTAssertTrue(normalized.layers[0].isValid)
        XCTAssertFalse(AtmosphereLayer(kind: nil, localName: "x", bookmark: nil).isValid)
    }

    func testLocalLayerIsValidAndNamed() {
        let layer = AtmosphereLayer(kind: nil, localName: "  my track \n", bookmark: Data([1, 2, 3]), volume: 0.5).clamped()
        XCTAssertTrue(layer.isLocal)
        XCTAssertTrue(layer.isValid)
        XCTAssertEqual(layer.localName, "my track")
    }

    func testLibraryDecodesLegacyAndEmptyJSON() throws {
        let empty = try JSONDecoder().decode(AtmosphereLibrary.self, from: Data("{}".utf8))
        XCTAssertEqual(empty.current.layers.count, 1)
        XCTAssertEqual(empty.current.primaryKind, .rain)
        XCTAssertEqual(empty.volume, 0.35, accuracy: 0.0001)
        XCTAssertTrue(empty.savedMixes.isEmpty)

        let legacy = """
        {"savedMixes":[{"name":"","layers":[]}],"current":{"id":"11111111-1111-1111-1111-111111111111","name":"","layers":[{"id":"22222222-2222-2222-2222-222222222222","kind":"ocean","volume":0.8}],"sleepMinutes":30},"volume":2}
        """
        let decoded = try JSONDecoder().decode(AtmosphereLibrary.self, from: Data(legacy.utf8))
        XCTAssertEqual(decoded.current.primaryKind, .ocean)
        XCTAssertEqual(decoded.current.sleepMinutes, 30)
        XCTAssertEqual(decoded.volume, 1)
        XCTAssertTrue(decoded.savedMixes.isEmpty)
    }

    func testSaveCurrentReplacesSameNameAndRemoves() {
        var library = AtmosphereLibrary()
        library.current = AtmosphereMix(name: "", layers: [
            AtmosphereLayer(kind: .rain, volume: 0.8),
            AtmosphereLayer(kind: .cafe, volume: 0.5)
        ], sleepMinutes: 45)
        XCTAssertFalse(library.saveCurrent(named: "   "))
        XCTAssertTrue(library.saveCurrent(named: "  Дождь и кафе  "))
        XCTAssertEqual(library.savedMixes.count, 1)
        XCTAssertEqual(library.savedMixes.first?.name, "Дождь и кафе")
        XCTAssertEqual(library.savedMixes.first?.layers.count, 2)
        XCTAssertEqual(library.current.name, "Дождь и кафе")

        library.current = .single(.ocean)
        XCTAssertTrue(library.saveCurrent(named: "дождь И КАФЕ"))
        XCTAssertEqual(library.savedMixes.count, 1)
        XCTAssertEqual(library.savedMixes.first?.primaryKind, .ocean)

        for index in 0..<(AtmosphereLibrary.maxSavedMixes + 4) {
            library.current = .single(.wind)
            XCTAssertTrue(library.saveCurrent(named: "Набор \(index)"))
        }
        XCTAssertEqual(library.savedMixes.count, AtmosphereLibrary.maxSavedMixes)
        XCTAssertEqual(library.savedMixes.first?.name, "Набор \(AtmosphereLibrary.maxSavedMixes + 3)")
        let id = library.savedMixes[0].id
        XCTAssertTrue(library.removeSavedMix(id: id))
        XCTAssertFalse(library.removeSavedMix(id: id))
    }

    func testLibraryStoreRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("spog-atmosphere-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("atmosphere.json")
        var library = AtmosphereLibrary()
        library.current = AtmosphereMix(name: "Микс", layers: [
            AtmosphereLayer(kind: .rain, volume: 0.7),
            AtmosphereLayer(kind: nil, localName: "My Song", bookmark: Data([9, 8, 7]), volume: 0.4)
        ], sleepMinutes: 60)
        library.volume = 0.5
        XCTAssertTrue(library.saveCurrent(named: "Микс"))
        try AtmosphereLibraryStore.save(library, to: url)
        let loaded = AtmosphereLibraryStore.load(from: url)
        XCTAssertEqual(loaded, library)

        let missing = AtmosphereLibraryStore.load(from: dir.appendingPathComponent("missing.json"))
        XCTAssertEqual(missing.current.primaryKind, .rain)
        XCTAssertEqual(missing.volume, 0.35, accuracy: 0.0001)
        XCTAssertTrue(missing.savedMixes.isEmpty)
    }

    func testLocalAudioBookmarkRoundTripAndValidation() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("spog-audio-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("My Track.m4a")
        try Data([0, 1, 2, 3]).write(to: file)

        XCTAssertTrue(LocalAudioBookmark.isSupported(url: file))
        XCTAssertFalse(LocalAudioBookmark.isSupported(url: dir.appendingPathComponent("notes.txt")))
        XCTAssertNil(LocalAudioBookmark.make(from: dir.appendingPathComponent("notes.txt")))
        XCTAssertEqual(LocalAudioBookmark.displayName(for: file), "My Track")

        let bookmark = try XCTUnwrap(LocalAudioBookmark.make(from: file))
        let resolved = try XCTUnwrap(LocalAudioBookmark.resolve(bookmark))
        XCTAssertEqual(resolved.resolvingSymlinksInPath().lastPathComponent, "My Track.m4a")
        XCTAssertEqual(resolved.resolvingSymlinksInPath().deletingLastPathComponent().path, dir.resolvingSymlinksInPath().path)
    }

    func testMirrorSettingsDecodeDefaultsAndPersistInAppSettings() throws {
        let decoded = try JSONDecoder().decode(MirrorSettings.self, from: Data("{}".utf8))
        XCTAssertTrue(decoded.isMirrored)
        let saved = AppSettings(mirror: MirrorSettings(isMirrored: false))
        let data = try JSONEncoder().encode(saved)
        let loaded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertFalse(loaded.mirror.isMirrored)

        // Old settings.json without the mirror field gets the default (mirrored).
        let legacy = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertTrue(legacy.mirror.isMirrored)

        // A malformed value falls back to the safe default (mirrored) instead of failing.
        let malformedMirror = try JSONDecoder().decode(MirrorSettings.self, from: Data("{\"isMirrored\":\"yes\"}".utf8))
        XCTAssertTrue(malformedMirror.isMirrored)
        let malformedSettings = try JSONDecoder().decode(AppSettings.self, from: Data("{\"mirror\":{\"isMirrored\":42}}".utf8))
        XCTAssertTrue(malformedSettings.mirror.isMirrored)
    }
}
