import XCTest
@testable import NachoComboCore

final class PetFullScreenHideTests: XCTestCase {
    func testConditionTable() {
        for fs in [false, true] { for pl in [false, true] { for ia in [false, true] {
            XCTAssertEqual(PetFullScreenHide.wantsHidden(fullScreen: fs, playing: pl, interacting: ia), fs && pl && !ia, "\(fs) \(pl) \(ia)")
        } } }
    }

    func testHidesOnlyAfterHideDelay() {
        var h = PetFullScreenHide()
        XCTAssertFalse(h.update(fullScreen: true, playing: true, interacting: false, now: 10))
        XCTAssertFalse(h.update(fullScreen: true, playing: true, interacting: false, now: 10.99))
        XCTAssertTrue(h.update(fullScreen: true, playing: true, interacting: false, now: 11.0))
    }

    func testReturnsOnlyAfterShowDelay() {
        var h = PetFullScreenHide()
        h.update(fullScreen: true, playing: true, interacting: false, now: 0)
        XCTAssertTrue(h.update(fullScreen: true, playing: true, interacting: false, now: 1))
        XCTAssertTrue(h.update(fullScreen: true, playing: false, interacting: false, now: 5))
        XCTAssertTrue(h.update(fullScreen: true, playing: false, interacting: false, now: 5.99))
        XCTAssertFalse(h.update(fullScreen: true, playing: false, interacting: false, now: 6.0))
    }

    func testShortBlipsDoNotFlap() {
        var h = PetFullScreenHide()
        var t = 0.0
        for _ in 0..<10 {  // playing flickers every 0.5 s: never reaches the delay
            XCTAssertFalse(h.update(fullScreen: true, playing: true, interacting: false, now: t)); t += 0.5
            XCTAssertFalse(h.update(fullScreen: true, playing: false, interacting: false, now: t)); t += 0.5
        }
        // hidden, then a blip of "not playing" shorter than the show delay keeps it hidden
        h.update(fullScreen: true, playing: true, interacting: false, now: 100)
        XCTAssertTrue(h.update(fullScreen: true, playing: true, interacting: false, now: 101))
        XCTAssertTrue(h.update(fullScreen: true, playing: false, interacting: false, now: 102))
        XCTAssertTrue(h.update(fullScreen: true, playing: true, interacting: false, now: 103))
        XCTAssertTrue(h.update(fullScreen: true, playing: false, interacting: false, now: 103.9))  // timer restarted
        XCTAssertTrue(h.update(fullScreen: true, playing: false, interacting: false, now: 104.8))
        XCTAssertFalse(h.update(fullScreen: true, playing: false, interacting: false, now: 104.9))
    }

    func testInteractionShowsAtOnceAndBlocksHiding() {
        var h = PetFullScreenHide()
        h.update(fullScreen: true, playing: true, interacting: true, now: 0)
        XCTAssertFalse(h.update(fullScreen: true, playing: true, interacting: true, now: 30))
        h.update(fullScreen: true, playing: true, interacting: false, now: 31)
        XCTAssertTrue(h.update(fullScreen: true, playing: true, interacting: false, now: 32))
        XCTAssertFalse(h.update(fullScreen: true, playing: true, interacting: true, now: 32.1))
    }

    func testLeavingFullScreenReturnsAfterDelay() {
        var h = PetFullScreenHide()
        h.update(fullScreen: true, playing: true, interacting: false, now: 0)
        XCTAssertTrue(h.update(fullScreen: true, playing: true, interacting: false, now: 1))
        h.update(fullScreen: false, playing: true, interacting: false, now: 2)
        XCTAssertFalse(h.update(fullScreen: false, playing: true, interacting: false, now: 3.5))
        h.reset(); XCTAssertFalse(h.hidden)
    }

    // MARK: playback detection

    private let tree: [Int32: Int32] = [200: 100, 300: 200, 400: 1, 500: 999]  // 300 -> 200 -> 100 (front)
    private func playing(_ a: [PetPowerAssertion], front: Int32 = 100, own: Int32 = 50, helper: @escaping (Int32) -> Bool = { _ in false }) -> Bool {
        PetPlaybackDetector.isPlaying(assertions: a, frontPID: front, ownPID: own, parentOf: { self.tree[$0] }, isHelperOfFront: helper)
    }
    private func a(_ pid: Int32, _ type: String = "PreventUserIdleDisplaySleep", _ name: String = "Video Wake Lock") -> PetPowerAssertion {
        PetPowerAssertion(pid: pid, type: type, name: name)
    }

    func testFrontAppAndDescendantsCount() {
        XCTAssertTrue(playing([a(100)]))
        XCTAssertTrue(playing([a(200)]))
        XCTAssertTrue(playing([a(300, "NoDisplaySleepAssertion")]))
    }

    func testOtherAppsAndNonDisplayAssertionsDoNotCount() {
        XCTAssertFalse(playing([a(400)]))
        XCTAssertFalse(playing([a(500)]))
        XCTAssertFalse(playing([a(100, "PreventUserIdleSystemSleep")]))
        XCTAssertFalse(playing([]))
    }

    func testHelperOutsideProcessTreeCountsWhenAppSaysSo() {
        XCTAssertFalse(playing([a(777)]))
        XCTAssertTrue(playing([a(777)], helper: { $0 == 777 }))
    }

    func testOwnAssertionsAreIgnored() {
        XCTAssertFalse(playing([a(50)], front: 50))
        XCTAssertFalse(playing([a(100, "PreventUserIdleDisplaySleep", "Nacho Combo Keep Awake")]))
        XCTAssertFalse(playing([a(100, "PreventUserIdleSystemSleep", "Nacho Combo LAN")]))
    }

    func testParentLoopDoesNotHang() {
        let loop: [Int32: Int32] = [10: 11, 11: 10]
        XCTAssertFalse(PetPlaybackDetector.isPlaying(assertions: [a(10)], frontPID: 100, ownPID: 1, parentOf: { loop[$0] }))
    }
}
