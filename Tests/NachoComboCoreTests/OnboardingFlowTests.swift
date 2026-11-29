import XCTest
@testable import NachoComboCore

/// NACHO-1948: 5단계 안내의 이동·단추 구성·키 매핑·문구 규칙.
final class OnboardingFlowTests: XCTestCase {
    func testFiveStepsWithPlainKoreanCopy() {
        let steps = OnboardingContent.steps
        XCTAssertEqual(steps.count, 5)
        XCTAssertEqual(steps.map(\.art), [.welcome, .combos, .gadgets, .boardAndPet, .anywhere])
        XCTAssertEqual(steps[0].title, "나초콤보에 오신 걸 환영해요")
        for s in steps {
            XCTAssertFalse(s.title.isEmpty)
            XCTAssertFalse(s.title.contains("\n"), "제목은 한 줄")
            XCTAssertTrue((2...3).contains(s.body.count), "설명은 2~3줄: \(s.title)")
            for line in s.body {
                XCTAssertTrue(line.hasSuffix("요.") || line.hasSuffix("요"), "해요체로 끝나야 한다: \(line)")
                XCTAssertFalse(line.contains("습니다"), "해요체: \(line)")
                for banned in ["MCP", "API", "모듈", "토글", "gadget", "Gadget"] {
                    XCTAssertFalse(line.contains(banned), "내부 용어 금지(\(banned)): \(line)")
                }
            }
        }
    }

    func testFirstPageButtons() {
        let f = OnboardingFlow()
        XCTAssertEqual(f.index, 0)
        XCTAssertEqual(f.buttons, OnboardingButtons(back: nil, forward: .next, leading: .skip))
        XCTAssertEqual(f.buttons.leading?.title, "건너뛰기")
        XCTAssertEqual(f.buttons.forward.title, "다음")
    }

    func testMiddlePageButtons() {
        var f = OnboardingFlow()
        _ = f.next()
        XCTAssertEqual(f.buttons, OnboardingButtons(back: .previous, forward: .next, leading: nil))
        XCTAssertEqual(f.buttons.back?.title, "이전")
    }

    func testLastPageButtons() {
        var f = OnboardingFlow(index: 4)
        XCTAssertTrue(f.isLast)
        XCTAssertEqual(f.buttons, OnboardingButtons(back: .previous, forward: .done, leading: nil))
        XCTAssertEqual(f.buttons.forward.title, "완료")
        XCTAssertEqual(f.next(), .completed)
    }

    func testBoundsDoNotMoveOutside() {
        var f = OnboardingFlow()
        XCTAssertEqual(f.previous(), .stayed, "첫 장에서 이전은 아무 일도 없다")
        XCTAssertEqual(f.index, 0)
        for i in 1...4 { XCTAssertEqual(f.next(), .moved); XCTAssertEqual(f.index, i) }
        XCTAssertEqual(f.next(), .completed)
        XCTAssertEqual(f.index, 4, "완료해도 장 번호는 넘치지 않는다")
        XCTAssertEqual(f.previous(), .moved)
        XCTAssertEqual(f.index, 3)
    }

    func testInitClampsIndex() {
        XCTAssertEqual(OnboardingFlow(index: -3).index, 0)
        XCTAssertEqual(OnboardingFlow(index: 99).index, 4)
    }

    func testKeyMapping() {
        var f = OnboardingFlow()
        XCTAssertEqual(f.handle(.escape), .skipped)
        XCTAssertEqual(f.handle(.right), .moved)
        XCTAssertEqual(f.index, 1)
        XCTAssertEqual(f.handle(.left), .moved)
        XCTAssertEqual(f.handle(.left), .stayed)
        f = OnboardingFlow(index: 4)
        XCTAssertEqual(f.handle(.right), .completed, "마지막 장에서 →는 완료")
        XCTAssertEqual(f.handle(.escape), .skipped, "어느 장에서든 Esc는 건너뛰기")
    }

    func testSkipAndDoneSaveSameSeenState() {
        XCTAssertEqual(OnboardingFlow.Result.skipped.endsFlow, true)
        XCTAssertEqual(OnboardingFlow.Result.completed.endsFlow, true)
        XCTAssertEqual(OnboardingFlow.Result.moved.endsFlow, false)
        XCTAssertEqual(OnboardingFlow.Result.stayed.endsFlow, false)
    }

    func testDotsHighlightCurrent() {
        let f = OnboardingFlow(index: 2)
        XCTAssertEqual(f.dots, [false, false, true, false, false])
        XCTAssertEqual(f.progressLabel, "3 / 5")
    }
}
