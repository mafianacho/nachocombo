import XCTest
@testable import NachoComboCore

/// NACHO-1948: 최초 설치 온보딩을 언제 자동으로 보여 줄지, 어디까지 봤다고 저장할지, 다른 안내와 겹치지 않게 하는 규칙.
final class OnboardingGateTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let name = "onboarding-test-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    // MARK: 표시 여부 판단

    func testFreshInstallShowsAndStoresViewing() {
        let o = OnboardingGate.decide(stored: nil, freshInstall: true)
        XCTAssertTrue(o.show)
        XCTAssertEqual(o.store, .viewing, "처음 표시할 때 「보는 중」으로 저장한다")
    }

    func testExistingInstallWithoutStoredValueNeverShows() {
        let o = OnboardingGate.decide(stored: nil, freshInstall: false)
        XCTAssertFalse(o.show, "업데이트한 기존 사용자에게는 자동으로 보이지 않는다")
        XCTAssertNil(o.store)
    }

    /// 첫 실행 중에 설정 파일이 생겨서 다음 실행은 freshInstall이 아니다. 그래도 도중에 끝낸 온보딩은 이어서 보인다.
    func testViewingShowsAgainEvenWhenNoLongerFreshInstall() {
        let o = OnboardingGate.decide(stored: .viewing, freshInstall: false)
        XCTAssertTrue(o.show)
        XCTAssertNil(o.store, "이미 「보는 중」이라 다시 쓰지 않는다")
    }

    func testSeenNeverShowsAutomatically() {
        for fresh in [true, false] {
            let o = OnboardingGate.decide(stored: .seen, freshInstall: fresh)
            XCTAssertFalse(o.show, "freshInstall=\(fresh)")
            XCTAssertNil(o.store)
        }
    }

    func testUnreadableStoredValueIsTreatedAsSeen() {
        let d = defaults()
        d.set("garbage", forKey: OnboardingGate.defaultsKey)
        XCTAssertFalse(OnboardingTracker(defaults: d).beginAutomatic(freshInstall: true))
    }

    // MARK: 저장

    func testTrackerFreshInstallShowsOnceThenSkipSaves() {
        let d = defaults()
        let tracker = OnboardingTracker(defaults: d)
        XCTAssertTrue(tracker.beginAutomatic(freshInstall: true))
        XCTAssertEqual(d.string(forKey: OnboardingGate.defaultsKey), "viewing")
        tracker.finish()
        XCTAssertEqual(d.string(forKey: OnboardingGate.defaultsKey), "seen")
        // 재실행(새 트래커, 이제 설정 파일이 있다)
        XCTAssertFalse(OnboardingTracker(defaults: d).beginAutomatic(freshInstall: false))
    }

    func testQuitMidwayShowsAgainNextLaunch() {
        let d = defaults()
        XCTAssertTrue(OnboardingTracker(defaults: d).beginAutomatic(freshInstall: true))
        // finish 없이 앱이 끝났다 → 다음 실행
        let next = OnboardingTracker(defaults: d)
        XCTAssertTrue(next.beginAutomatic(freshInstall: false))
        XCTAssertEqual(d.string(forKey: OnboardingGate.defaultsKey), "viewing")
    }

    func testExistingInstallLeavesDefaultsUntouched() {
        let d = defaults()
        XCTAssertFalse(OnboardingTracker(defaults: d).beginAutomatic(freshInstall: false))
        XCTAssertNil(d.object(forKey: OnboardingGate.defaultsKey))
    }

    /// 「Reset All Settings」는 설정 파일을 다시 쓸 뿐 이 저장값은 건드리지 않는다. 그래서 reset 뒤에도 다시 자동 표시하지 않는다.
    func testAfterResetAllSettingsDoesNotShowAgain() {
        let d = defaults()
        let first = OnboardingTracker(defaults: d)
        XCTAssertTrue(first.beginAutomatic(freshInstall: true))
        first.finish()
        // reset 뒤 실행: 설정 파일이 있다(freshInstall=false), 사용자가 파일을 지웠어도(freshInstall=true) 본 것은 그대로다.
        XCTAssertFalse(OnboardingTracker(defaults: d).beginAutomatic(freshInstall: false))
        XCTAssertFalse(OnboardingTracker(defaults: d).beginAutomatic(freshInstall: true))
    }

    func testManualReplayDoesNotChangeStoredValue() {
        let d = defaults()
        let tracker = OnboardingTracker(defaults: d)
        // 본 것 → 다시 보기 → 끝내도 그대로
        d.set("seen", forKey: OnboardingGate.defaultsKey)
        tracker.beginManual()
        tracker.finish()
        XCTAssertEqual(d.string(forKey: OnboardingGate.defaultsKey), "seen")
        // 보는 중 → 다시 보기 → 끝내도 「보는 중」 그대로(자동 표시를 끝낸 것이 아니다)
        d.set("viewing", forKey: OnboardingGate.defaultsKey)
        tracker.beginManual()
        tracker.finish()
        XCTAssertEqual(d.string(forKey: OnboardingGate.defaultsKey), "viewing")
        // 저장값이 없을 때도 만들지 않는다
        d.removeObject(forKey: OnboardingGate.defaultsKey)
        tracker.beginManual()
        tracker.finish()
        XCTAssertNil(d.object(forKey: OnboardingGate.defaultsKey))
    }

    // MARK: 겹침 방지

    func testOtherNoticesWaitWhileOnboardingIsOpen() {
        let tracker = OnboardingTracker(defaults: defaults())
        var ran: [String] = []
        XCTAssertFalse(tracker.deferIfActive { ran.append("before") }, "온보딩이 없으면 바로 실행하라고 알린다")
        XCTAssertTrue(tracker.beginAutomatic(freshInstall: true))
        XCTAssertTrue(tracker.isActive)
        XCTAssertTrue(tracker.deferIfActive { ran.append("whatsnew") })
        XCTAssertTrue(tracker.deferIfActive { ran.append("update") })
        XCTAssertEqual(ran, [], "온보딩이 떠 있는 동안에는 실행하지 않는다")
        tracker.finish()
        XCTAssertFalse(tracker.isActive)
        XCTAssertEqual(ran, ["whatsnew", "update"], "닫은 뒤 순서대로 한 번씩")
        tracker.finish()
        XCTAssertEqual(ran.count, 2, "다시 부르지 않는다")
    }

    func testManualReplayAlsoHoldsOtherNotices() {
        let tracker = OnboardingTracker(defaults: defaults())
        tracker.beginManual()
        XCTAssertTrue(tracker.isActive)
        var ran = 0
        XCTAssertTrue(tracker.deferIfActive { ran += 1 })
        tracker.finish()
        XCTAssertEqual(ran, 1)
    }
}
