import AppKit
import XCTest
@testable import NachoCombo
@testable import NachoComboCore

/// NACHO-1948: 최초 설치 안내 창을 단계마다 라이트·다크로 그리고(5장 × 2 = 10장), 건너뛴 뒤의 콤보 페이지(환영 상태)를 그린다.
/// macOS 오프스크린 렌더이고 실제 Mac 화면이 아니다(창 테두리·그림자 없음). 데이터는 모두 가짜다.
/// 그림은 .build/bento-captures에 쓰고, base64 조각은 로그(BENTO-CAPTURE 줄)로 CI에 남긴다.
final class OnboardingCaptureTests: XCTestCase {
    override func setUp() {
        super.setUp()
        _ = NSApplication.shared
    }

    private let names = ["welcome", "combos", "gadgets", "board-pet", "anywhere"]

    func testFiveStepsInLightAndDark() throws {
        let window = OnboardingWindow()
        for (i, step) in OnboardingContent.steps.enumerated() {
            window.show(i, animated: false)
            let text = HubU9.joined(window)
            XCTAssertTrue(text.contains(step.title.replacingOccurrences(of: "\u{2060}", with: "")) || text.contains(UI.joinHangulWords(step.title)), "제목: \(step.title)")
            for line in step.body { XCTAssertTrue(text.contains(line) || text.contains(UI.joinHangulWords(line)), "설명: \(line)") }
            for dark in [false, true] { try snap(window, dark: dark, name: "onboarding-\(i + 1)-\(names[i])") }
        }
    }

    func testButtonsPerPage() {
        let window = OnboardingWindow()
        func titles() -> [String] {
            ["onboarding-left", "onboarding-right"].compactMap { id in
                HubU9.find(BrandButton.self, in: window.contentView!, where: { $0.accessibilityIdentifier() == id && !$0.isHidden })?.title
            }
        }
        XCTAssertEqual(titles(), ["건너뛰기", "다음"])
        window.show(2, animated: false)
        XCTAssertEqual(titles(), ["이전", "다음"])
        window.show(4, animated: false)
        XCTAssertEqual(titles(), ["이전", "완료"])
    }

    func testKeysAndFinishOnce() {
        let window = OnboardingWindow()
        var results: [OnboardingFlow.Result] = []
        window.onFinish = { results.append($0) }
        window.handle(.right)
        XCTAssertEqual(window.flow.index, 1)
        window.handle(.left)
        window.handle(.left)
        XCTAssertEqual(window.flow.index, 0)
        window.handle(.escape)
        window.handle(.escape)
        window.close()
        XCTAssertEqual(results, [.skipped], "건너뛰기는 한 번만 알린다")
        XCTAssertFalse(window.isVisible)

        let last = OnboardingWindow(startAt: 4)
        var done: [OnboardingFlow.Result] = []
        last.onFinish = { done.append($0) }
        last.handle(.right)
        XCTAssertEqual(done, [.completed])
    }

    func testPresenterSavesSeenOnlyForAutomaticTour() {
        let name = "onboarding-presenter-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        let p = OnboardingPresenter(tracker: OnboardingTracker(defaults: d))
        XCTAssertTrue(p.showIfFirstRun(freshInstall: true))
        XCTAssertEqual(d.string(forKey: OnboardingGate.defaultsKey), "viewing")
        var late = 0
        XCTAssertTrue(p.deferIfShowing { late += 1 }, "떠 있는 동안 다른 안내는 미룬다")
        XCTAssertEqual(late, 0)
        p.closeForDebug()
        XCTAssertEqual(late, 1)

        // 다시 보기: 저장값 그대로
        d.set("seen", forKey: OnboardingGate.defaultsKey)
        p.showAgain()
        XCTAssertTrue(p.isShowing)
        p.closeForDebug()
        XCTAssertEqual(d.string(forKey: OnboardingGate.defaultsKey), "seen")
        XCTAssertFalse(p.showIfFirstRun(freshInstall: false))
        d.removePersistentDomain(forName: name)
    }

    func testArtDescriptionsExistForEveryArt() {
        for art in OnboardingArt.allCases { XCTAssertFalse(OnboardingArtView.description(of: art).isEmpty) }
    }

    /// 건너뛴 뒤: 콤보 페이지가 환영 상태로 보인다(앱의 첫 실행과 같은 설정).
    func testComboPageAfterSkip() throws {
        for dark in [false, true] {
            let host = SettingsPanelCaptureTests.PanelHost()
            let controller = BentoWindowController(host: host, settingsHost: host)
            host.window = controller.window
            controller.window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let size = BentoWindowController.defaultSize
            controller.window.setContentSize(size)
            controller.reload()
            controller.settingsPanel?.combos.welcome = true
            controller.openPanel(SettingsEntry.firstRunCombo.route, bringToFront: false, animated: false)
            controller.window.contentView?.layoutSubtreeIfNeeded()
            XCTAssertTrue(HubU9.joined(controller.window).localizedCaseInsensitiveContains("Welcome to Nacho Combo"))
            let view = try XCTUnwrap(controller.window.contentView)
            controller.window.contentView = nil
            try render(view, size: size, dark: dark, name: "onboarding-after-skip-combos")
        }
    }

    // MARK: 그리기

    private func snap(_ window: NSWindow, dark: Bool, name: String) throws {
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let root = try XCTUnwrap(window.contentView)
        root.frame = NSRect(origin: .zero, size: OnboardingWindow.contentSize)
        root.layoutSubtreeIfNeeded()
        root.displayIfNeeded()
        let rep = try XCTUnwrap(root.bitmapImageRepForCachingDisplay(in: root.bounds))
        root.cacheDisplay(in: root.bounds, to: rep)
        try emit(try XCTUnwrap(rep.representation(using: .png, properties: [:])), name: "\(name)-\(dark ? "dark" : "light")")
    }

    private func render(_ view: NSView, size: NSSize, dark: Bool, name: String) throws {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = view
        view.frame = NSRect(origin: .zero, size: size)
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        try emit(try XCTUnwrap(rep.representation(using: .png, properties: [:])), name: "\(name)-\(dark ? "dark" : "light")")
    }

    private func emit(_ png: Data, name: String) throws {
        let dir = HubU9.outDir()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try png.write(to: dir.appendingPathComponent("\(name).png"))
        let b64 = png.base64EncodedString()
        let chunk = 3000
        var idx = b64.startIndex
        var i = 0
        let n = (b64.count + chunk - 1) / chunk
        while idx < b64.endIndex {
            let end = b64.index(idx, offsetBy: chunk, limitedBy: b64.endIndex) ?? b64.endIndex
            print("BENTO-CAPTURE \(name) \(i + 1)/\(n) \(b64[idx..<end]) .")
            fflush(stdout)
            idx = end
            i += 1
        }
        XCTAssertGreaterThan(png.count, 3_000, "\(name) is not empty")
    }
}
