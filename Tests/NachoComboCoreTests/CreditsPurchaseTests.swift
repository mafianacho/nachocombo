import XCTest
@testable import NachoComboCore

/// NACHO-1952: 크레딧이 모자라면 "나초타운에서 충전하기"로 구매 페이지를 연다. 앱은 주소만 열고 결제 API는 부르지 않는다.
final class CreditsPurchaseTests: XCTestCase {
    private func usage(remaining: Int = 0, exhausted: Bool = false, low: Bool = false, block: String? = nil) -> PetUsage {
        PetUsage(remaining: remaining, availableToStart: nil, blockReason: block, lightChatUsed: nil, lightChatCap: nil,
                 planID: nil, allowance: nil, period: nil, resetAt: nil, exhausted: exhausted, lowBalance: low)
    }

    private func config(_ packs: Bool?) -> PetClientConfig {
        var c = PetClientConfig.fallback
        c.creditPacksEnabled = packs
        return c
    }

    func testPurchaseURLProduction() {
        let s = PetSettings()
        XCTAssertEqual(CreditsPurchase.url(settings: s)?.absoluteString, "https://nachotown.com/credits?from=nachocombo")
    }

    func testPurchaseURLDevAndCustomUseSetting() {
        var s = PetSettings()
        s.serverMode = .local
        XCTAssertNil(CreditsPurchase.url(settings: s), "개발 서버는 설정값이 없으면 주소가 없다(버튼 숨김)")
        s.customCreditsURL = "https://dev.nachotown.com/credits"
        XCTAssertEqual(CreditsPurchase.url(settings: s)?.absoluteString, "https://dev.nachotown.com/credits?from=nachocombo")
        s.serverMode = .custom
        s.customCreditsURL = "ftp://x.example/credits"
        XCTAssertNil(CreditsPurchase.url(settings: s), "http(s)가 아니면 열지 않는다")
        s.customCreditsURL = "https://user:pw@x.example/credits"
        XCTAssertNil(CreditsPurchase.url(settings: s), "주소에 아이디/비밀번호를 넣지 않는다")
        s.customCreditsURL = "http://example.com/credits"
        XCTAssertNil(CreditsPurchase.url(settings: s), "루프백이 아닌 http는 열지 않는다")
        s.customCreditsURL = "http://127.0.0.1:3000/credits"
        XCTAssertEqual(CreditsPurchase.url(settings: s)?.absoluteString, "http://127.0.0.1:3000/credits?from=nachocombo")
    }

    func testPurchaseURLCarriesNoTokenOrPersonalData() {
        let u = CreditsPurchase.url(settings: PetSettings())!
        XCTAssertEqual(URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.map { $0.name }, ["from"])
    }

    func testButtonHiddenWhenPacksDisabled() {
        let short = usage(exhausted: true)
        XCTAssertTrue(CreditsPurchase.showsButton(usage: short, config: config(nil)), "필드가 없는 옛 서버는 보이는 쪽")
        XCTAssertTrue(CreditsPurchase.showsButton(usage: short, config: config(true)))
        XCTAssertFalse(CreditsPurchase.showsButton(usage: short, config: config(false)))
        XCTAssertTrue(CreditsPurchase.showsButton(usage: short, config: nil), "설정을 아직 못 읽었으면 보이는 쪽")
    }

    func testShortStateDecidesButton() {
        XCTAssertTrue(CreditsPurchase.isShort(usage(exhausted: true)))
        XCTAssertTrue(CreditsPurchase.isShort(usage(block: "credits_exhausted")))
        XCTAssertTrue(CreditsPurchase.isShort(usage(remaining: 0)))
        XCTAssertFalse(CreditsPurchase.isShort(usage(remaining: 50)))
        XCTAssertFalse(CreditsPurchase.isShort(usage(remaining: 50, block: "heavy_daily_limit")), "다른 한도는 충전으로 풀리지 않는다")
        XCTAssertTrue(CreditsPurchase.isLow(usage(remaining: 5, low: true)))
        XCTAssertFalse(CreditsPurchase.isLow(usage(remaining: 500)))
    }

    func testRechargedWhenShortBecomesEnough() {
        let before = usage(exhausted: true)
        let after = usage(remaining: 300)
        XCTAssertTrue(CreditsPurchase.recharged(before: before, after: after))
        XCTAssertFalse(CreditsPurchase.recharged(before: after, after: after), "이미 충분했으면 알리지 않는다")
        XCTAssertFalse(CreditsPurchase.recharged(before: before, after: before), "그대로 부족이면 알리지 않는다")
        XCTAssertFalse(CreditsPurchase.recharged(before: nil, after: after), "처음 읽은 값은 전환이 아니다")
    }

    func testRefreshThrottle() {
        let t0 = Date(timeIntervalSince1970: 1_000)
        XCTAssertTrue(CreditsPurchase.mayRefresh(last: nil, now: t0))
        XCTAssertFalse(CreditsPurchase.mayRefresh(last: t0, now: t0.addingTimeInterval(3)))
        XCTAssertTrue(CreditsPurchase.mayRefresh(last: t0, now: t0.addingTimeInterval(5)))
    }

    func testClientConfigReadsCreditPacksEnabled() throws {
        func decode(_ json: String) -> PetClientConfig? { PetClientConfig.decode(Data(json.utf8)) }
        XCTAssertEqual(decode("{\"credit_packs_enabled\":false}")?.creditPacksEnabled, false)
        XCTAssertEqual(decode("{\"credit_packs_enabled\":true}")?.creditPacksEnabled, true)
        XCTAssertNil(decode("{}")?.creditPacksEnabled)
    }

    func testTranscriptShowsChargeLinkAndRechargedNotice() {
        var st = PetSessionState()
        st.settingsCreditsURL = CreditsPurchase.url(settings: PetSettings())
        st.chat.usage = usage(exhausted: true)
        func lineTexts(_ st: PetSessionState, now: Date = Date()) -> [(text: String, links: [URL])] {
            PetTranscript.items(st, undoSecondsLeft: { _ in nil }, now: now).compactMap { item in
                if case let .line(l) = item { return (l.parts.map { $0.text }.joined(), l.parts.compactMap { $0.link }) }
                return nil
            }
        }
        let short = lineTexts(st)
        XCTAssertTrue(short.contains { $0.text.contains("나초타운에서 충전하기") && $0.links.contains(PetLinks.url("credits")) })
        st.config = config(false)
        XCTAssertFalse(lineTexts(st).contains { $0.text.contains("충전하기") }, "credit_packs_enabled=false면 버튼이 없다")

        let t = Date(timeIntervalSince1970: 5_000)
        st.config = nil
        st.chat.usage = usage(remaining: 300)
        st.rechargedAt = t
        let done = lineTexts(st, now: t.addingTimeInterval(10))
        XCTAssertTrue(done.contains { $0.text.contains("충전됐어요") })
        XCTAssertFalse(done.contains { $0.text.contains("충전하기") })
        XCTAssertFalse(lineTexts(st, now: t.addingTimeInterval(600)).contains { $0.text.contains("충전됐어요") }, "한참 뒤에는 걷는다")
    }
}
