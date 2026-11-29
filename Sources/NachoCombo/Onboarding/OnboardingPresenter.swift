import AppKit
import NachoComboCore

/// 최초 설치 안내를 띄운다(NACHO-1948). 표시 여부·저장·겹침 방지는 Core의 `OnboardingTracker`가 정한다.
final class OnboardingPresenter {
    static let shared = OnboardingPresenter()

    let tracker: OnboardingTracker
    private var window: OnboardingWindow?
    /// 이 창 위에 띄울 위치(위젯 창). 없으면 화면 가운데.
    var anchor: () -> NSWindow? = { nil }
    /// 끝났을 때(닫은 뒤 콤보 페이지를 보이게 하는 등).
    var onFinish: ((OnboardingFlow.Result) -> Void)?

    init(tracker: OnboardingTracker = OnboardingTracker()) { self.tracker = tracker }

    var isShowing: Bool { window != nil }

    /// 실행 직후 한 번. 최초 설치이거나 도중에 끝낸 적이 있으면 띄우고 true.
    @discardableResult
    func showIfFirstRun(freshInstall: Bool, startAt: Int = 0) -> Bool {
        guard tracker.beginAutomatic(freshInstall: freshInstall) else { return false }
        present(startAt: startAt)
        return true
    }

    /// 「둘러보기…」: 항상 1장부터. 「본 것」 저장값은 바꾸지 않는다. 이미 떠 있으면 앞으로 가져온다.
    func showAgain(startAt: Int = 0) {
        if let w = window { bringFront(w); return }
        tracker.beginManual()
        present(startAt: startAt)
    }

    /// 온보딩이 떠 있는 동안에는 다른 자동 안내를 닫은 뒤로 미룬다. 미뤘으면 true.
    func deferIfShowing(_ work: @escaping () -> Void) -> Bool { tracker.deferIfActive(work) }

    /// 디버그 제어(`--debug-ctl`)용: 떠 있는 안내를 저장값을 바꾸지 않고 닫는다.
    func closeForDebug() {
        guard let w = window else { return }
        w.onFinish = nil
        w.orderOut(nil)
        window = nil
        tracker.finish()
    }

    private func present(startAt: Int) {
        let w = OnboardingWindow(startAt: startAt)
        w.onFinish = { [weak self] result in
            guard let self = self else { return }
            self.window = nil
            self.tracker.finish()
            self.onFinish?(result)
        }
        window = w
        place(w)
        bringFront(w)
    }

    private func place(_ w: NSWindow) {
        if let host = anchor(), host.isVisible {
            let f = host.frame
            w.setFrameOrigin(NSPoint(x: f.midX - w.frame.width / 2, y: f.midY - w.frame.height / 2))
        } else {
            w.center()
        }
    }

    private func bringFront(_ w: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }
}
