import AppKit
import NachoComboCore

/// 최초 설치 안내(NACHO-1948). 위젯 창 위에 뜨는 둥근 모서리 모달: 위쪽 진행 점, 왼쪽 굵은 제목과 설명, 오른쪽 그림, 아래 단추.
/// 판단·이동·키 매핑은 Core(`OnboardingFlow`)가 하고 이 창은 그리기만 한다. Esc = 건너뛰기, ←/→ = 이전/다음.
final class OnboardingWindow: NSWindow {
    static let contentSize = NSSize(width: 740, height: 420)
    private static let textWidth: CGFloat = 300

    private(set) var flow: OnboardingFlow
    private let steps: [OnboardingStep]
    /// 끝났을 때(완료·건너뛰기·닫기). 한 번만 불린다.
    var onFinish: ((OnboardingFlow.Result) -> Void)?
    private var finished = false

    private let dotsRow = NSStackView()
    private var dotViews: [NSView] = []
    private let titleLabel = NSTextField(wrappingLabelWithString: "")
    private let bodyStack = UI.vstack([], spacing: 8)
    private let art = OnboardingArtView()
    private var leftButton: BrandButton!
    private var rightButton: BrandButton!
    private let leftHolder = NSView()
    private let rightHolder = NSView()

    init(steps: [OnboardingStep] = OnboardingContent.steps, startAt: Int = 0) {
        self.steps = steps
        self.flow = OnboardingFlow(index: startAt, count: steps.count)
        super.init(contentRect: NSRect(origin: .zero, size: OnboardingWindow.contentSize),
                   styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        title = "나초콤보 둘러보기"
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        level = .floating
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        build()
        show(flow.index, animated: false)
    }

    // MARK: 구성

    private func build() {
        let root = RoundedPaperView()
        contentView = root

        dotsRow.orientation = .horizontal
        dotsRow.spacing = 8
        dotsRow.translatesAutoresizingMaskIntoConstraints = false
        for _ in steps {
            let dot = DotView()
            dotViews.append(dot)
            dotsRow.addArrangedSubview(dot)
        }

        titleLabel.font = Brand.body(24, weight: .bold)
        titleLabel.textColor = Brand.ink
        titleLabel.maximumNumberOfLines = 2
        titleLabel.preferredMaxLayoutWidth = Self.textWidth
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.setAccessibilityRole(.staticText)

        let text = UI.vstack([titleLabel, bodyStack], spacing: 14)
        text.translatesAutoresizingMaskIntoConstraints = false

        leftButton = BrandButton("건너뛰기", style: .secondary) { [weak self] in self?.tapLeft() }
        rightButton = BrandButton("다음", style: .primary) { [weak self] in self?.tapRight() }
        leftButton.setAccessibilityIdentifier("onboarding-left")
        rightButton.setAccessibilityIdentifier("onboarding-right")
        let buttons = UI.hstack([leftButton, UI.spacer(), rightButton], spacing: 12)

        for v in [dotsRow, text, art, buttons] as [NSView] { root.addSubview(v) }
        let m: CGFloat = 36
        NSLayoutConstraint.activate([
            dotsRow.topAnchor.constraint(equalTo: root.topAnchor, constant: 30),
            dotsRow.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            text.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: m),
            text.topAnchor.constraint(equalTo: root.topAnchor, constant: 92),
            text.widthAnchor.constraint(equalToConstant: Self.textWidth),
            art.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -m),
            art.topAnchor.constraint(equalTo: root.topAnchor, constant: 72),
            buttons.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: m),
            buttons.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -m),
            buttons.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -26),
        ])
        dotsRow.setAccessibilityElement(true)
        dotsRow.setAccessibilityRole(.group)
    }

    // MARK: 표시

    /// 장을 보여 준다. 모션 줄이기가 켜져 있으면 바로 바꾸고, 아니면 그림만 짧게 서서히 바꾼다.
    func show(_ index: Int, animated: Bool = true) {
        flow = OnboardingFlow(index: index, count: steps.count)
        let step = steps[flow.index]
        titleLabel.stringValue = UI.joinHangulWords(step.title)
        for v in bodyStack.arrangedSubviews { bodyStack.removeArrangedSubview(v); v.removeFromSuperview() }
        for line in step.body {
            bodyStack.addArrangedSubview(UI.wrapLabel(line, width: Self.textWidth, style: .body, color: Brand.ink2))
        }
        let apply = { [self] in art.art = step.art }
        if animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            art.alphaValue = 0.2
            apply()
            NSAnimationContext.runAnimationGroup { $0.duration = 0.18; self.art.animator().alphaValue = 1 }
        } else {
            apply()
            art.alphaValue = 1
        }
        for (i, on) in flow.dots.enumerated() { (dotViews[i] as? DotView)?.current = on }
        dotsRow.setAccessibilityLabel("진행: \(flow.progressLabel)")
        let b = flow.buttons
        leftButton.title = (b.leading ?? b.back)?.title ?? ""
        leftButton.isHidden = (b.leading ?? b.back) == nil
        rightButton.title = b.forward.title
        // 단계가 바뀐 것을 VoiceOver에 알린다.
        NSAccessibility.post(element: titleLabel, notification: .layoutChanged)
    }

    // MARK: 동작

    private func tapLeft() {
        let b = flow.buttons
        guard let action = b.leading ?? b.back else { return }
        apply(flow.perform(action))
    }

    private func tapRight() { apply(flow.perform(flow.buttons.forward)) }

    /// 키 하나를 Core 규칙대로 처리한다(시험에서도 부른다).
    func handle(_ key: OnboardingKey) { apply(flow.handle(key)) }

    private func apply(_ result: OnboardingFlow.Result) {
        switch result {
        case .moved: show(flow.index)
        case .stayed: break
        case .completed, .skipped: finish(result)
        }
    }

    private func finish(_ result: OnboardingFlow.Result) {
        guard !finished else { return }
        finished = true
        orderOut(nil)
        onFinish?(result)
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123: handle(.left)
        case 124: handle(.right)
        case 53: handle(.escape)
        default: super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) { handle(.escape) }

    /// 닫기 단추도 건너뛰기와 같다(「본 것」으로 저장). 앱을 끝내는 경우는 여기를 지나지 않아 「보는 중」으로 남는다.
    override func performClose(_ sender: Any?) { handle(.escape) }
    override func close() { if finished { super.close() } else { handle(.escape) } }
    override var canBecomeKey: Bool { true }
}

// MARK: - 부품

/// 둥근 모서리 종이 바탕.
private final class RoundedPaperView: NSView {
    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            Brand.paper.setFill()
            bounds.fill()
        }
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

/// 진행 점. 지금 장은 나초색으로 길게.
private final class DotView: NSView {
    var current = false { didSet { needsDisplay = true; invalidateIntrinsicContentSize() } }
    override var intrinsicContentSize: NSSize { NSSize(width: current ? 22 : 8, height: 8) }
    override func draw(_ dirtyRect: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            (current ? Brand.nachoDeep : Brand.line).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 4, yRadius: 4).fill()
        }
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}
