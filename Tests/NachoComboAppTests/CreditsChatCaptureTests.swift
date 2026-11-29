import AppKit
import XCTest
@testable import NachoCombo
@testable import NachoComboCore

/// NACHO-1952: 채팅창의 크레딧 부족 안내 + 「나초타운에서 충전하기」, 충전 뒤 「충전됐어요」 안내. 진짜 PetChatWindow와
/// PetTranscript 규칙으로 오프스크린에 그린다(macOS CI 렌더, 실제 Mac 화면이 아니다). 대화는 시험용 가짜 자료다.
final class CreditsChatCaptureTests: XCTestCase {
    override func setUp() {
        super.setUp()
        _ = NSApplication.shared
    }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var outDir: URL { URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build/bento-captures") }

    private func usage(remaining: Int, exhausted: Bool, block: String? = nil) -> PetUsage {
        PetUsage(remaining: remaining, availableToStart: nil, blockReason: block, lightChatUsed: nil, lightChatCap: nil,
                 planID: "free", allowance: 300, period: "week", resetAt: nil, exhausted: exhausted, lowBalance: false)
    }

    private func state(_ u: PetUsage) -> PetSessionState {
        var st = PetSessionState()
        st.auth = .signedIn
        st.creditsURL = CreditsPurchase.url(settings: PetSettings())
        st.chat.phase = .connected
        var t = ChatTurn(clientMsgID: "c1", userText: "오늘 일정 정리해 줘")
        t.status = .failed(ErrorText.userMessage(code: "credits_exhausted", reason: "credits_exhausted", fallback: ""))
        st.chat.turns = [t]
        st.chat.usage = u
        return st
    }

    private func shoot(_ name: String, dark: Bool, st: PetSessionState) throws {
        let chat = PetChatWindow(module: nil, size: PetChatSize(width: 380, height: 540))
        chat.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        chat.show(items: PetTranscript.items(st, undoSecondsLeft: { _ in nil }, now: now))
        let content = try XCTUnwrap(chat.contentView)
        content.layoutSubtreeIfNeeded()
        content.displayIfNeeded()
        let rep = try XCTUnwrap(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: rep)
        let png = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let label = "\(name)-\(dark ? "dark" : "light")"
        try png.write(to: outDir.appendingPathComponent("\(label).png"))
        let b64 = png.base64EncodedString()
        let chunk = 3000
        let n = (b64.count + chunk - 1) / chunk
        var i = 0
        var idx = b64.startIndex
        while idx < b64.endIndex {
            let end = b64.index(idx, offsetBy: chunk, limitedBy: b64.endIndex) ?? b64.endIndex
            print("BENTO-CAPTURE \(label) \(i + 1)/\(n) \(b64[idx..<end])")
            idx = end
            i += 1
        }
        XCTAssertGreaterThan(png.count, 2_000, "\(label) is not empty")
    }

    func testChatShortShowsChargeButton() throws {
        let st = state(usage(remaining: 0, exhausted: true, block: "credits_exhausted"))
        let items = PetTranscript.items(st, undoSecondsLeft: { _ in nil }, now: now)
        XCTAssertTrue(items.contains { if case let .line(l) = $0 { return l.parts.contains { $0.text == "나초타운에서 충전하기" } } else { return false } })
        for dark in [false, true] { try shoot("chat-credits-short", dark: dark, st: st) }
    }

    func testChatRechargedShowsNoticeAndLiftsShortNotice() throws {
        var st = state(usage(remaining: 300, exhausted: false))
        st.rechargedAt = now.addingTimeInterval(-3)
        let items = PetTranscript.items(st, undoSecondsLeft: { _ in nil }, now: now)
        let texts = items.compactMap { item -> String? in if case let .line(l) = item { return l.parts.map { $0.text }.joined() } else { return nil } }
        XCTAssertTrue(texts.contains { $0.contains("충전됐어요") }, "\(texts)")
        XCTAssertFalse(texts.contains { $0.contains("충전하기") })
        for dark in [false, true] { try shoot("chat-credits-recharged", dark: dark, st: st) }
    }
}
