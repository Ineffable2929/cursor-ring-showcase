import Foundation
import Testing
import CoreGraphics
#if !REVIEW_RUNNER
@testable import CursorRingCore
#endif

struct GestureTests {
    private func trace(_ points: [CGPoint], duration: Double = 0.8,
                       start: Double = 10, recognizer: inout CircleRecognizer) -> [Double] {
        points.enumerated().compactMap { index, point in
            let t = start + Double(index) / Double(max(1, points.count - 1)) * duration
            return recognizer.add(point, at: t) ? t : nil
        }
    }
    private func circle(radius: Double = 35, turns: Double = 1, reverse: Bool = false,
                        wobble: Double = 0) -> [CGPoint] {
        (0...80).map { i in
            let angle = Double(i) / 80 * .pi * 2 * turns * (reverse ? -1 : 1)
            let r = radius + sin(angle * 3) * wobble
            return CGPoint(x: 700 + cos(angle) * r, y: -300 + sin(angle) * r)
        }
    }
    @Test func testRecognizesClockwiseAndCounterclockwiseOnce() {
        for reverse in [false, true] {
            var recognizer = CircleRecognizer()
            #expect(trace(circle(reverse: reverse), recognizer: &recognizer).count == 1)
        }
    }
    @Test func testRecognizesImperfectHumanLoop() {
        var recognizer = CircleRecognizer()
        #expect(trace(circle(wobble: 5), recognizer: &recognizer).count == 1)
    }
    @Test func testRejectsLinesArcsOversizedAndTinyLoops() {
        let line = (0...80).map { CGPoint(x: $0 * 2, y: $0) }
        for points in [line, circle(turns: 0.65), circle(radius: 180), circle(radius: 5)] {
            var recognizer = CircleRecognizer()
            #expect(trace(points, recognizer: &recognizer).isEmpty)
        }
    }
    @Test func testRejectsZigzagAndOutAndBack() {
        let zigzag = (0...80).map { CGPoint(x: $0 % 2 == 0 ? 0 : 70, y: $0 % 3 * 30) }
        let backtrack = (0...80).map { CGPoint(x: $0 <= 40 ? $0 * 2 : (80 - $0) * 2, y: 20) }
        for points in [zigzag, backtrack] {
            var recognizer = CircleRecognizer()
            #expect(trace(points, recognizer: &recognizer).isEmpty)
        }
    }
    @Test func testExpiresSlowGestureAndResetsAfterDrag() {
        var recognizer = CircleRecognizer()
        #expect(trace(circle(), duration: 5, recognizer: &recognizer).isEmpty)
        recognizer.reset()
        _ = trace(Array(circle().prefix(50)), start: 30, recognizer: &recognizer)
        recognizer.reset()
        #expect(trace(Array(circle().suffix(31)), start: 31, recognizer: &recognizer).isEmpty)
    }
    @Test func testCooldownPreventsRepeatedOpening() {
        var recognizer = CircleRecognizer()
        #expect(trace(circle(), recognizer: &recognizer).count == 1)
        #expect(trace(circle(), start: 10.81, recognizer: &recognizer).isEmpty)
        #expect(trace(circle(), start: 14, recognizer: &recognizer).count == 1)
    }
    @Test func testInvalidSamplesDoNotPoisonNextGesture() {
        var recognizer = CircleRecognizer()
        let invalidPoint = recognizer.add(CGPoint(x: Double.nan, y: 0), at: 1)
        let invalidTime = recognizer.add(.zero, at: .infinity)
        #expect(!invalidPoint)
        #expect(!invalidTime)
        #expect(trace(circle(), recognizer: &recognizer).count == 1)
    }
}

struct GeometryTests {
    @Test func testClampsToScreenWithNegativeOrigin() {
        let frame = CGRect(x: -1440, y: 80, width: 1440, height: 820)
        let bottomLeft = RingGeometry.origin(pointer: CGPoint(x: -1438, y: 82), size: 340, visibleFrame: frame)
        #expect(bottomLeft == CGPoint(x: -1440, y: 80))
        let topRight = RingGeometry.origin(pointer: CGPoint(x: -2, y: 898), size: 340, visibleFrame: frame)
        #expect(topRight == CGPoint(x: -340, y: 560))
    }
    @Test func testIconsStartAtTopAndFollowClockwise() {
        #expect(RingGeometry.iconCenter(index: 0, count: 4, radius: 100, center: CGPoint(x: 170, y: 170)) == CGPoint(x: 170, y: 70))
        let right = RingGeometry.iconCenter(index: 1, count: 4, radius: 100, center: CGPoint(x: 170, y: 170))
        #expect(abs(right.x - 270) < 0.001)
        #expect(abs(right.y - 170) < 0.001)
    }
}

struct PreferenceTests {
    let extra = FavoriteApp(bundleID: "org.example.Test", name: "Test", path: "/Applications/Test.app")
    @Test func testAddRemoveAndReorderPreserveOtherApps() {
        var preferences = Preferences()
        let original = preferences.favorites
        #expect(original.count == 5)
        let added = preferences.add(extra)
        let duplicate = preferences.add(extra)
        #expect(added)
        #expect(!duplicate)
        preferences.move(id: extra.id, to: 0)
        #expect(preferences.favorites.first == extra)
        #expect(Array(preferences.favorites.dropFirst()) == original)
        preferences.remove(id: extra.id)
        #expect(preferences.favorites == original)
    }
    @Test func testMissingIDAndOutOfBoundsMoveAreSafe() {
        var preferences = Preferences()
        let original = preferences.favorites
        preferences.move(id: "missing", to: 0)
        guard let first = original.first else { Issue.record("Missing default apps"); return }
        preferences.move(id: first.id, to: -1)
        preferences.move(id: first.id, to: 100)
        #expect(preferences.favorites == original)
    }
    @Test func testFavoritesAreCappedToAvoidCrowdedRing() {
        var preferences = Preferences()
        for i in 0..<20 {
            _ = preferences.add(FavoriteApp(bundleID: "test.\(i)", name: "App", path: "/Applications/\(i).app"))
        }
        #expect(preferences.favorites.count == 12)
    }
    @Test func testEmptySelectionAndSettingsSurviveRelaunch() throws {
        let suite = "CursorRingTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var preferences = Preferences()
        preferences.favorites = []
        preferences.gestureEnabled = false
        preferences.sensitivity = 0.8
        preferences.shortcut = 2
        try PreferenceStore(defaults: defaults).save(preferences)
        #expect(PreferenceStore(defaults: defaults).load() == preferences)
    }
    @Test func testSanitizesInvalidSettingsAndDuplicateEntries() {
        var preferences = Preferences()
        preferences.favorites = [extra, extra]
        preferences.sensitivity = 50
        preferences.shortcut = 400
        preferences.sanitize()
        #expect(preferences.favorites == [extra])
        #expect(preferences.sensitivity == 1)
        #expect(preferences.shortcut == 1)
    }
    @Test func testCorruptPreferenceDataFallsBackToDefaults() throws {
        let suite = "CursorRingTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("broken".utf8), forKey: "preferences.v1")
        #expect(PreferenceStore(defaults: defaults).load().favorites.count == 5)
    }
}
