import Foundation

/// 안내 한 장의 그림 종류. 실제 그림은 앱 쪽이 이 값으로 그린다.
public enum OnboardingArt: String, Equatable, CaseIterable {
    case welcome, combos, gadgets, boardAndPet, anywhere
}

/// 안내 한 장: 굵은 제목 한 줄과 설명 2~3줄, 그림 종류.
public struct OnboardingStep: Equatable {
    public let title: String
    public let body: [String]
    public let art: OnboardingArt
}

/// 5장 구성. 해요체·쉬운 말, 화면에 실제로 있는 이름만 쓴다.
public enum OnboardingContent {
    public static let steps: [OnboardingStep] = [
        OnboardingStep(
            title: "나초콤보에 오신 걸 환영해요",
            body: ["나초콤보는 메뉴 막대에 사는 작은 도구 상자예요.",
                   "도구는 처음에 모두 꺼져 있어요.",
                   "필요한 것만 골라서 켜면 돼요."],
            art: .welcome),
        OnboardingStep(
            title: "콤보로 한 번에 켜요",
            body: ["비슷한 도구를 묶은 것이 콤보예요. 하나를 고르면 도구 여러 개가 함께 켜져요.",
                   "켜기 전에 무엇이 바뀌고 어떤 권한이 필요한지 미리 보여 줘요.",
                   "마음에 안 들면 「Undo」를 눌러 원래대로 돌려요."],
            art: .combos),
        OnboardingStep(
            title: "도구는 하나씩도 켜요",
            body: ["위젯 창에 모든 도구가 타일로 모여 있어요.",
                   "타일을 누르면 오른쪽에 설정·단축키·권한 탭이 열리고, 스위치로 켜고 꺼요.",
                   "권한이 필요한 도구는 켜기 전에 안내가 먼저 떠요."],
            art: .gadgets),
        OnboardingStep(
            title: "위젯 보드와 나초 펫",
            body: ["「위젯 편집」으로 타일의 위치와 크기를 바꾸고, 숨긴 위젯도 다시 보이게 해요.",
                   "메뉴 막대에 고정한 도구는 작은 보드로 바로 열려요.",
                   "나초 펫은 화면 구석에서 대화하는 나초예요. 도구에서 따로 켜요."],
            art: .boardAndPet),
        OnboardingStep(
            title: "언제든 여기서",
            body: ["메뉴 막대의 나초 아이콘을 누르면 콤보, 위젯 보드, 설정이 바로 나와요.",
                   "이 안내는 메뉴의 「둘러보기…」나 설정의 일반 탭에서 다시 볼 수 있어요."],
            art: .anywhere),
    ]
}

/// 단추 하나가 하는 일.
public enum OnboardingAction: Equatable {
    case skip, previous, next, done

    public var title: String {
        switch self {
        case .skip: return "건너뛰기"
        case .previous: return "이전"
        case .next: return "다음"
        case .done: return "완료"
        }
    }
}

/// 한 장의 단추 구성. 첫 장 `건너뛰기`·`다음`, 중간 `이전`·`다음`, 마지막 `이전`·`완료`.
public struct OnboardingButtons: Equatable {
    /// 왼쪽 단추(이전). 첫 장에는 없다.
    public let back: OnboardingAction?
    /// 오른쪽의 주 단추(다음 또는 완료).
    public let forward: OnboardingAction
    /// 첫 장에만 있는 건너뛰기.
    public let leading: OnboardingAction?
}

public enum OnboardingKey: Equatable {
    case escape, left, right
}

/// 장 이동. 값 타입이라 시험하기 쉽다.
public struct OnboardingFlow: Equatable {
    public enum Result: Equatable {
        case moved, stayed, completed, skipped

        /// 안내가 끝났는지(완료·건너뛰기).
        public var endsFlow: Bool { self == .completed || self == .skipped }
    }

    public let count: Int
    public private(set) var index: Int

    public init(index: Int = 0, count: Int = OnboardingContent.steps.count) {
        self.count = max(1, count)
        self.index = max(0, min(self.count - 1, index))
    }

    public var isFirst: Bool { index == 0 }
    public var isLast: Bool { index == count - 1 }

    public var buttons: OnboardingButtons {
        OnboardingButtons(back: isFirst ? nil : .previous, forward: isLast ? .done : .next, leading: isFirst ? .skip : nil)
    }

    /// 진행 점: 단계 수만큼, 지금 장만 true.
    public var dots: [Bool] { (0..<count).map { $0 == index } }
    public var progressLabel: String { "\(index + 1) / \(count)" }

    public mutating func next() -> Result {
        if isLast { return .completed }
        index += 1
        return .moved
    }

    public mutating func previous() -> Result {
        if isFirst { return .stayed }
        index -= 1
        return .moved
    }

    /// Esc = 건너뛰기, ← = 이전, → = 다음(마지막 장에서는 완료).
    public mutating func handle(_ key: OnboardingKey) -> Result {
        switch key {
        case .escape: return .skipped
        case .left: return previous()
        case .right: return next()
        }
    }

    /// 단추를 눌렀을 때.
    public mutating func perform(_ action: OnboardingAction) -> Result {
        switch action {
        case .skip: return .skipped
        case .previous: return previous()
        case .next, .done: return next()
        }
    }
}
