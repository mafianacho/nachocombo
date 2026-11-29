import AppKit
import NachoComboCore

/// 안내 각 장의 오른쪽 그림. 실제 화면을 아주 단순하게 줄여 벡터로 그리고, 화살표로 짚는다.
/// 비트맵 스크린샷은 쓰지 않는다. 색은 `Brand`의 동적 색이라 라이트·다크를 따른다. 움직임이 없어 모션 줄이기와 무관하다.
final class OnboardingArtView: NSView {
    static let size = NSSize(width: 340, height: 270)

    var art: OnboardingArt = .welcome { didSet { needsDisplay = true; setAccessibilityLabel(Self.description(of: art)) } }

    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { Self.size }

    init(art: OnboardingArt = .welcome) {
        self.art = art
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        translatesAutoresizingMaskIntoConstraints = false
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel(Self.description(of: art))
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    /// VoiceOver가 읽는 그림 설명.
    static func description(of art: OnboardingArt) -> String {
        switch art {
        case .welcome: return "그림: 메뉴 막대 오른쪽의 나초 상자 아이콘을 화살표가 가리키고, 아래에 꺼진 도구 타일이 있어요."
        case .combos: return "그림: 콤보 카드 세 장 가운데 하나를 고르면 오른쪽에 바뀌는 것이 미리 보이고, 되돌리기 단추가 있어요."
        case .gadgets: return "그림: 도구 타일 가운데 하나를 누르면 오른쪽에 설정·단축키·권한 탭과 스위치가 있는 패널이 열려요."
        case .boardAndPet: return "그림: 위젯 편집 중인 타일 보드와, 화면 구석에서 말풍선으로 대화하는 나초 펫이에요."
        case .anywhere: return "그림: 나초 아이콘을 누르면 Combo, Widget Board, 새로운 기능, 둘러보기, Settings 메뉴가 펼쳐지고, 창 위쪽에 설정 알약이 있어요."
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let frame = bounds.insetBy(dx: 0.5, dy: 0.5)
            let card = NSBezierPath(roundedRect: frame, xRadius: 14, yRadius: 14)
            Brand.paper2.setFill()
            card.fill()
            Brand.line.setStroke()
            card.lineWidth = 1
            card.stroke()
            NSGraphicsContext.saveGraphicsState()
            card.addClip()
            switch art {
            case .welcome: drawWelcome()
            case .combos: drawCombos()
            case .gadgets: drawGadgets()
            case .boardAndPet: drawBoardAndPet()
            case .anywhere: drawAnywhere()
            }
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    // MARK: 그리기 도구

    private var accent: NSColor { Brand.nachoDeep }

    private func rounded(_ r: NSRect, radius: CGFloat = 8, fill: NSColor? = Brand.paper, stroke: NSColor? = Brand.line,
                         width: CGFloat = 1, dash: Bool = false) {
        let p = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
        if let fill = fill { fill.setFill(); p.fill() }
        if let stroke = stroke {
            stroke.setStroke()
            p.lineWidth = width
            if dash { p.setLineDash([4, 3], count: 2, phase: 0) }
            p.stroke()
        }
    }

    private func text(_ s: String, in r: NSRect, size: CGFloat = 11, weight: NSFont.Weight = .regular,
                      color: NSColor = Brand.ink, align: NSTextAlignment = .center) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [.font: Brand.body(size, weight: weight), .foregroundColor: color,
                                                           .paragraphStyle: style]
        let h = (s as NSString).size(withAttributes: attributes).height
        (s as NSString).draw(in: NSRect(x: r.minX, y: r.midY - h / 2, width: r.width, height: h), withAttributes: attributes)
    }

    private func symbol(_ name: String, in r: NSRect, color: NSColor = Brand.ink, size: CGFloat = 14) {
        guard let image = UI.symbol(name, size: size, weight: .medium) else { return }
        let tinted = image.copy() as? NSImage ?? image
        tinted.lockFocus()
        color.set()
        NSRect(origin: .zero, size: tinted.size).fill(using: .sourceAtop)
        tinted.unlockFocus()
        let s = tinted.size
        // 뒤집힌 뷰에서 심볼이 거꾸로 그려지지 않게 respectFlipped를 켠다.
        tinted.draw(in: NSRect(x: r.midX - s.width / 2, y: r.midY - s.height / 2, width: s.width, height: s.height),
                    from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    private func bar(_ r: NSRect, color: NSColor = Brand.line) {
        let p = NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2)
        color.setFill()
        p.fill()
    }

    private func toggle(_ r: NSRect, on: Bool) {
        let track = NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2)
        (on ? Brand.guac : Brand.line).setFill()
        track.fill()
        let d = r.height - 4
        let x = on ? r.maxX - d - 2 : r.minX + 2
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(x: x, y: r.minY + 2, width: d, height: d)).fill()
    }

    /// 굽은 화살표(끝에 머리). `bend`는 휘는 정도(+는 시계 방향).
    private func arrow(from a: NSPoint, to b: NSPoint, bend: CGFloat = 24) {
        let mid = NSPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(1, hypot(dx, dy))
        let control = NSPoint(x: mid.x - dy / len * bend, y: mid.y + dx / len * bend)
        let path = NSBezierPath()
        path.move(to: a)
        path.curve(to: b, controlPoint1: control, controlPoint2: control)
        accent.setStroke()
        path.lineWidth = 2.5
        path.lineCapStyle = .round
        path.stroke()
        let angle = atan2(b.y - control.y, b.x - control.x)
        let head = NSBezierPath()
        let size: CGFloat = 10
        head.move(to: b)
        head.line(to: NSPoint(x: b.x - size * cos(angle - .pi / 7), y: b.y - size * sin(angle - .pi / 7)))
        head.line(to: NSPoint(x: b.x - size * cos(angle + .pi / 7), y: b.y - size * sin(angle + .pi / 7)))
        head.close()
        accent.setFill()
        head.fill()
    }

    private func menuBar(_ r: NSRect, highlight: Bool = true) -> NSRect {
        rounded(r, radius: 0, fill: Brand.paper, stroke: nil)
        Brand.line.setFill()
        NSRect(x: r.minX, y: r.maxY - 1, width: r.width, height: 1).fill()
        var x = r.maxX - 14
        for _ in 0..<2 { bar(NSRect(x: x - 14, y: r.midY - 3, width: 14, height: 6), color: Brand.line); x -= 24 }
        let icon = NSRect(x: x - 20, y: r.midY - 10, width: 20, height: 20)
        if highlight { rounded(icon.insetBy(dx: -3, dy: -2), radius: 6, fill: Brand.nacho.withAlphaComponent(0.35), stroke: accent, width: 1.5) }
        symbol("shippingbox.fill", in: icon, color: Brand.ink, size: 13)
        return icon
    }

    private func tile(_ r: NSRect, symbolName: String, selected: Bool = false, on: Bool = false, dashed: Bool = false) {
        rounded(r, radius: 8, fill: on ? Brand.nacho.withAlphaComponent(0.25) : Brand.paper,
                stroke: selected ? accent : Brand.line, width: selected ? 2 : 1, dash: dashed)
        symbol(symbolName, in: r, color: on || selected ? Brand.ink : Brand.ink2, size: 15)
    }

    // MARK: 1. 환영

    private func drawWelcome() {
        let w = bounds.width
        let icon = menuBar(NSRect(x: 0, y: 0, width: w, height: 30))
        // 꺼진 도구 타일 6개
        let names = ["rectangle.3.group", "macwindow", "keyboard", "photo.on.rectangle", "moon", "calendar"]
        for (i, name) in names.enumerated() {
            let r = NSRect(x: 40 + CGFloat(i % 3) * 82, y: 130 + CGFloat(i / 3) * 66, width: 70, height: 54)
            tile(r, symbolName: name)
            toggle(NSRect(x: r.midX - 11, y: r.maxY - 12, width: 22, height: 10), on: false)
        }
        rounded(NSRect(x: 40, y: 64, width: 236, height: 44), radius: 10)
        text("도구는 처음엔 모두 꺼져 있어요", in: NSRect(x: 40, y: 64, width: 236, height: 44), size: 12, weight: .semibold)
        arrow(from: NSPoint(x: 258, y: 66), to: NSPoint(x: icon.midX, y: icon.maxY + 12), bend: -22)
    }

    // MARK: 2. 콤보

    private func drawCombos() {
        let cardNames = ["square.stack.3d.up.fill", "bolt.fill", "sparkles"]
        for (i, name) in cardNames.enumerated() {
            let r = NSRect(x: 16, y: 22 + CGFloat(i) * 72, width: 124, height: 62)
            let picked = i == 1
            rounded(r, radius: 10, fill: picked ? Brand.nacho.withAlphaComponent(0.28) : Brand.paper,
                    stroke: picked ? accent : Brand.line, width: picked ? 2 : 1)
            symbol(name, in: NSRect(x: r.minX + 8, y: r.minY + 8, width: 24, height: 24), color: Brand.ink, size: 15)
            bar(NSRect(x: r.minX + 40, y: r.minY + 14, width: 60, height: 8), color: Brand.ink2.withAlphaComponent(0.55))
            bar(NSRect(x: r.minX + 10, y: r.minY + 40, width: 96, height: 6))
            bar(NSRect(x: r.minX + 10, y: r.minY + 50, width: 70, height: 6))
        }
        // 바뀌는 것 미리 보기
        let preview = NSRect(x: 170, y: 22, width: 156, height: 170)
        rounded(preview, radius: 12)
        text("바뀌는 것", in: NSRect(x: preview.minX + 12, y: preview.minY + 8, width: 120, height: 18), size: 12, weight: .semibold, align: .left)
        for i in 0..<3 {
            let y = preview.minY + 40 + CGFloat(i) * 26
            symbol("checkmark.circle.fill", in: NSRect(x: preview.minX + 10, y: y, width: 18, height: 18), color: Brand.guac, size: 13)
            bar(NSRect(x: preview.minX + 36, y: y + 6, width: 80 - CGFloat(i) * 10, height: 7), color: Brand.ink2.withAlphaComponent(0.4))
        }
        symbol("lock.fill", in: NSRect(x: preview.minX + 10, y: preview.minY + 122, width: 18, height: 18), color: Brand.salsa, size: 12)
        text("필요한 권한", in: NSRect(x: preview.minX + 34, y: preview.minY + 122, width: 100, height: 18), size: 11, color: Brand.ink2, align: .left)
        // 주문·되돌리기
        let order = NSRect(x: 170, y: 206, width: 74, height: 30)
        rounded(order, radius: 8, fill: Brand.nacho, stroke: Brand.onNacho, width: 1.5)
        text("Order", in: order, size: 12, weight: .semibold, color: Brand.onNacho)
        let undo = NSRect(x: 252, y: 206, width: 74, height: 30)
        rounded(undo, radius: 8)
        text("Undo", in: undo, size: 12, weight: .semibold)
        arrow(from: NSPoint(x: 142, y: 112), to: NSPoint(x: 168, y: 100), bend: -10)
    }

    // MARK: 3. 도구 하나씩

    private func drawGadgets() {
        let names = ["rectangle.3.group", "macwindow", "keyboard", "photo.on.rectangle", "moon", "calendar",
                     "doc.on.clipboard", "speaker.wave.2", "internaldrive"]
        for (i, name) in names.enumerated() {
            let r = NSRect(x: 14 + CGFloat(i % 3) * 52, y: 22 + CGFloat(i / 3) * 52, width: 44, height: 44)
            tile(r, symbolName: name, selected: i == 4, on: i == 1 || i == 6)
        }
        let panel = NSRect(x: 176, y: 14, width: 150, height: 240)
        rounded(panel, radius: 12)
        // 탭
        let tabs = ["설정", "단축키", "권한"]
        for (i, t) in tabs.enumerated() {
            let r = NSRect(x: panel.minX + 8 + CGFloat(i) * 46, y: panel.minY + 10, width: 44, height: 22)
            if i == 0 { rounded(r, radius: 11, fill: Brand.nacho.withAlphaComponent(0.35), stroke: nil) }
            text(t, in: r, size: 10.5, weight: i == 0 ? .semibold : .regular, color: i == 0 ? Brand.ink : Brand.ink2)
        }
        // 스위치 행
        text("사용", in: NSRect(x: panel.minX + 14, y: panel.minY + 50, width: 60, height: 18), size: 12, weight: .semibold, align: .left)
        toggle(NSRect(x: panel.maxX - 52, y: panel.minY + 52, width: 36, height: 16), on: true)
        bar(NSRect(x: panel.minX + 14, y: panel.minY + 80, width: 110, height: 6))
        bar(NSRect(x: panel.minX + 14, y: panel.minY + 92, width: 80, height: 6))
        // 권한 카드
        let perm = NSRect(x: panel.minX + 10, y: panel.minY + 124, width: panel.width - 20, height: 62)
        rounded(perm, radius: 8, fill: Brand.paper2, stroke: Brand.salsa)
        symbol("lock.shield", in: NSRect(x: perm.minX + 6, y: perm.minY + 6, width: 20, height: 20), color: Brand.salsa, size: 14)
        text("권한이 필요해요", in: NSRect(x: perm.minX + 30, y: perm.minY + 6, width: 100, height: 20), size: 10.5, weight: .semibold, align: .left)
        let allow = NSRect(x: perm.minX + 10, y: perm.minY + 34, width: 60, height: 20)
        rounded(allow, radius: 6, fill: Brand.nacho, stroke: Brand.onNacho)
        text("Allow…", in: allow, size: 10.5, weight: .semibold, color: Brand.onNacho)
        arrow(from: NSPoint(x: 120, y: 90), to: NSPoint(x: panel.minX - 4, y: 70), bend: -18)
    }

    // MARK: 4. 위젯 보드와 펫

    private func drawBoardAndPet() {
        let pill = NSRect(x: 232, y: 14, width: 92, height: 26)
        rounded(pill, radius: 13, fill: Brand.nacho.withAlphaComponent(0.4), stroke: accent, width: 1.5)
        text("위젯 편집", in: pill, size: 11.5, weight: .semibold)
        let names = ["rectangle.3.group", "macwindow", "keyboard", "photo.on.rectangle", "moon", "calendar"]
        for (i, name) in names.enumerated() {
            let r = NSRect(x: 18 + CGFloat(i % 3) * 58, y: 56 + CGFloat(i / 3) * 58, width: 48, height: 48)
            tile(r, symbolName: name, on: true, dashed: true)
            // 가장자리의 「−」 단추
            let badge = NSRect(x: r.minX - 5, y: r.minY - 5, width: 15, height: 15)
            NSColor(srgbRed: 0.85, green: 0.25, blue: 0.2, alpha: 1).setFill()
            NSBezierPath(ovalIn: badge).fill()
            NSColor.white.setFill()
            NSRect(x: badge.minX + 4, y: badge.midY - 1, width: 7, height: 2).fill()
        }
        // 메뉴 막대에 고정한 작은 보드
        let mini = NSRect(x: 16, y: 178, width: 160, height: 38)
        rounded(mini, radius: 9, fill: Brand.board, stroke: Brand.boardLine)
        for i in 0..<3 { bar(NSRect(x: mini.minX + 14 + CGFloat(i) * 48, y: mini.midY - 5, width: 36, height: 10), color: Brand.boardMute.withAlphaComponent(0.7)) }
        // 펫과 말풍선
        let bubble = NSRect(x: 196, y: 130, width: 132, height: 54)
        rounded(bubble, radius: 12)
        text("안녕! 뭐 도와줄까?", in: bubble, size: 12, weight: .semibold)
        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: 280, y: 183))
        tail.line(to: NSPoint(x: 296, y: 183))
        tail.line(to: NSPoint(x: 296, y: 204))
        tail.close()
        Brand.paper.setFill()
        tail.fill()
        let pet = NSRect(x: 276, y: 206, width: 44, height: 44)
        Brand.nacho.setFill()
        NSBezierPath(ovalIn: pet).fill()
        Brand.onNacho.setFill()
        NSBezierPath(ovalIn: NSRect(x: pet.minX + 11, y: pet.minY + 16, width: 6, height: 7)).fill()
        NSBezierPath(ovalIn: NSRect(x: pet.maxX - 17, y: pet.minY + 16, width: 6, height: 7)).fill()
        let smile = NSBezierPath()
        smile.move(to: NSPoint(x: pet.minX + 15, y: pet.minY + 29))
        smile.curve(to: NSPoint(x: pet.maxX - 15, y: pet.minY + 29), controlPoint1: NSPoint(x: pet.midX - 4, y: pet.minY + 36), controlPoint2: NSPoint(x: pet.midX + 4, y: pet.minY + 36))
        Brand.onNacho.setStroke()
        smile.lineWidth = 2
        smile.lineCapStyle = .round
        smile.stroke()
        arrow(from: NSPoint(x: 226, y: 46), to: NSPoint(x: 190, y: 62), bend: 12)
    }

    // MARK: 5. 언제든 여기서

    private func drawAnywhere() {
        let w = bounds.width
        let icon = menuBar(NSRect(x: 0, y: 0, width: w, height: 30))
        let menu = NSRect(x: 24, y: 44, width: 150, height: 150)
        rounded(menu, radius: 10)
        let items = ["Combo", "Widget Board…", "새로운 기능…", "둘러보기…", "Settings…"]
        for (i, item) in items.enumerated() {
            let r = NSRect(x: menu.minX + 6, y: menu.minY + 6 + CGFloat(i) * 28, width: menu.width - 12, height: 26)
            let on = item == "둘러보기…"
            if on { rounded(r, radius: 6, fill: Brand.nacho.withAlphaComponent(0.4), stroke: accent, width: 1.5) }
            text(item, in: NSRect(x: r.minX + 10, y: r.minY, width: r.width - 14, height: r.height), size: 12, weight: on ? .semibold : .regular, align: .left)
        }
        // 창 위쪽 「설정」 알약
        let win = NSRect(x: 16, y: 204, width: 308, height: 50)
        rounded(win, radius: 10, fill: Brand.paper)
        for i in 0..<4 { bar(NSRect(x: win.minX + 12 + CGFloat(i) * 34, y: win.minY + 22, width: 26, height: 14)) }
        let pill = NSRect(x: win.maxX - 62, y: win.minY + 10, width: 52, height: 24)
        rounded(pill, radius: 12, fill: Brand.nacho.withAlphaComponent(0.4), stroke: accent, width: 1.5)
        text("설정", in: pill, size: 11.5, weight: .semibold)
        arrow(from: NSPoint(x: 214, y: 120), to: NSPoint(x: menu.maxX + 2, y: menu.minY + 6 + 3 * 28 + 13), bend: -12)
        text("여기서 다시 볼 수 있어요", in: NSRect(x: 190, y: 100, width: 146, height: 18), size: 10.5, color: Brand.ink2, align: .left)
    }
}
