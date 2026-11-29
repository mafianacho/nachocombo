import Foundation

/// 최초 설치 안내(온보딩)를 어디까지 봤는지. 저장값이 없으면 아직 한 번도 열지 않은 것이다.
public enum OnboardingState: String, Equatable {
    /// 열었지만 끝내지 않았다(도중에 앱을 끝낸 경우). 다음 실행에도 이어서 보여 준다.
    case viewing
    /// 끝까지 봤거나 건너뛰었다. 다시 자동으로 보여 주지 않는다.
    case seen
}

/// 온보딩을 자동으로 보여 줄지 판단한다. 판단만 하고 저장은 `OnboardingTracker`가 한다.
public enum OnboardingGate {
    /// 저장 상태를 담는 UserDefaults 키 하나.
    public static let defaultsKey = "onboarding.state"

    public struct Outcome: Equatable {
        public let show: Bool
        /// nil이면 저장값을 바꾸지 않는다.
        public let store: OnboardingState?
    }

    /// - 저장값 없음 + 신규 설치(`freshInstall`, 설정 파일이 없던 첫 실행): 보여 주고 「보는 중」으로 저장한다.
    ///   설정 파일은 첫 실행 중에 생겨 다음 실행은 신규 설치가 아니므로, 끝내기 전까지 이 저장값이 이어서 보여 주는 근거다.
    /// - 저장값 없음 + 기존 설치(업데이트): 보여 주지 않고 저장하지 않는다.
    /// - 보는 중: 신규 설치 여부와 상관없이 이어서 보여 준다(저장은 그대로).
    /// - 봄: 보여 주지 않는다. 「Reset All Settings」는 이 저장값을 건드리지 않으므로 reset 뒤에도 다시 뜨지 않는다.
    public static func decide(stored: OnboardingState?, freshInstall: Bool) -> Outcome {
        switch stored {
        case nil: return freshInstall ? Outcome(show: true, store: .viewing) : Outcome(show: false, store: nil)
        case .viewing?: return Outcome(show: true, store: nil)
        case .seen?: return Outcome(show: false, store: nil)
        }
    }
}

/// 판단 결과를 UserDefaults에 적용하고, 온보딩이 떠 있는 동안 다른 자동 안내를 미룬다.
public final class OnboardingTracker {
    private let defaults: UserDefaults
    private var automatic = false
    private var deferred: [() -> Void] = []
    /// 온보딩이 떠 있는지(자동이든 다시 보기든).
    public private(set) var isActive = false

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// 저장된 상태. 알 수 없는 값은 「봄」으로 본다(잘못 저장된 값 때문에 안내가 반복되지 않게).
    public var state: OnboardingState? {
        guard let raw = defaults.string(forKey: OnboardingGate.defaultsKey) else { return nil }
        return OnboardingState(rawValue: raw) ?? .seen
    }

    /// 실행 직후 한 번: 자동으로 보여 줘야 하면 true(그 전에 「보는 중」을 저장하고 `isActive`가 된다).
    public func beginAutomatic(freshInstall: Bool) -> Bool {
        let outcome = OnboardingGate.decide(stored: state, freshInstall: freshInstall)
        if let value = outcome.store { defaults.set(value.rawValue, forKey: OnboardingGate.defaultsKey) }
        if outcome.show { automatic = true; isActive = true }
        return outcome.show
    }

    /// 「둘러보기…」로 다시 열 때. 저장값은 바꾸지 않는다.
    public func beginManual() {
        automatic = false
        isActive = true
    }

    /// 끝까지 봤거나 건너뛰었다. 자동 표시였으면 「봄」으로 저장하고, 다시 보기였으면 저장값을 그대로 둔다.
    /// 미뤄 둔 안내를 이어서 실행한다.
    public func finish() {
        guard isActive else { return }
        if automatic { defaults.set(OnboardingState.seen.rawValue, forKey: OnboardingGate.defaultsKey) }
        automatic = false
        isActive = false
        let pending = deferred
        deferred = []
        pending.forEach { $0() }
    }

    /// 다른 자동 안내(「새로운 기능」, 업데이트 알림, 권한 안내)를 띄우기 전에 부른다.
    /// 온보딩이 떠 있으면 `work`를 닫은 뒤로 미루고 true, 아니면 아무것도 하지 않고 false(호출한 쪽이 바로 실행한다).
    public func deferIfActive(_ work: @escaping () -> Void) -> Bool {
        guard isActive else { return false }
        deferred.append(work)
        return true
    }
}
