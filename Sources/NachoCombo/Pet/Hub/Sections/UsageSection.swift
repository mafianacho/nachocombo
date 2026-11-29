import AppKit
import NachoComboCore

/// 사용량·요금제(H1 읽기): `GET /api/v1/me/usage`를 HubAPI로 불러 보여 준다. 사용 내역·요금제 보기(U9)는 UsageSection+Ledger/Plans에 있다.
/// 구매는 앱 안에서 하지 않는다: 「나초타운에서 충전하기」가 기본 브라우저로 구매 페이지 주소만 연다(NACHO-1952).
final class UsageSection: HubSectionBase {
    /// 사용 내역 목록(더 보기용). `UsageSection+Ledger.swift`가 쓴다.
    var ledgerList: HubListView?
    /// `GET /client/config`의 `credit_packs_enabled`(false면 충전 버튼을 숨긴다). nil = 못 읽었거나 옛 서버 → 보인다.
    var config: PetClientConfig?
    private var activeObserver: NSObjectProtocol?
    private var lastActivated: Date?

    init() { super.init(id: .usage) }

    override func activate(_ ctx: HubContext) {
        super.activate(ctx)
        // 브라우저에서 충전하고 돌아오면 잔액을 다시 읽는다(5초 안에는 다시 읽지 않는다).
        if activeObserver == nil {
            activeObserver = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil,
                                                                    queue: .main) { [weak self] _ in self?.reloadOnActivate() }
        }
    }

    deinit { if let o = activeObserver { NotificationCenter.default.removeObserver(o) } }

    /// 사용량 첫 화면이 보일 때만(내역·요금제 하위 화면에서는 덮어쓰지 않는다).
    func reloadOnActivate() {
        let t = Date()
        guard usageScreenShown, state.window?.isVisible == true, CreditsPurchase.mayRefresh(last: lastActivated, now: t) else { return }
        lastActivated = t
        load()
    }

    /// 사용량 첫 화면이 떠 있는가(하위 화면에서는 false).
    var usageScreenShown = false

    override func load() {
        guard let client = ctx.client else { state.show(.failed("로그인이 필요해요.")); return }
        state.show(.loading)
        let endpoint = client.endpoint
        client.send({ HubAPI.get(endpoint, "/api/v1/me/usage", bearer: $0) }) { [weak self] result in
            guard let self = self else { return }
            self.onMain {
                switch result {
                case let .failure(e): self.state.show(.failed(e.text))
                case let .success(resp):
                    guard let usage = PetServerAPI.decodeUsage(resp.body) else { self.state.show(.failed(PetAPIError.badResponse.text)); return }
                    self.show(usage)
                    self.loadConfig(for: usage)
                }
            }
        }
    }

    /// 크레딧 팩 판매 여부를 읽고(로그인 없이 읽는 설정) 바뀌었으면 다시 그린다. 못 읽으면 보이는 쪽으로 둔다.
    private func loadConfig(for usage: PetUsage) {
        // 구매 주소가 없으면 버튼이 없으니 설정을 읽을 까닭도 없다.
        guard ctx.creditsURL != nil, let client = ctx.client else { return }
        let endpoint = client.endpoint
        client.send({ _ in HubAccountAPI.clientConfig(endpoint) }) { [weak self] result in
            guard let self = self, case let .success(resp) = result, let c = PetClientConfig.decode(resp.body) else { return }
            self.onMain {
                guard self.config != c else { return }
                self.config = c
                if self.usageScreenShown { self.show(usage) }
            }
        }
    }

    /// 충전 버튼. 부족·거의 없음이면 주 버튼, 평소에는 보조 버튼. 주소가 없거나 서버가 팩 판매를 끄면 nil.
    func chargeButton(for u: PetUsage) -> PetPill? {
        guard let url = ctx.creditsURL, CreditsPurchase.packsEnabled(config) else { return nil }
        let open = { [weak self] in self?.ctx.openURL(url) }
        return CreditsPurchase.isLow(u)
            ? HubKit.primaryButton(CreditsPurchase.buttonTitle, symbol: "creditcard") { open() }
            : HubKit.secondaryButton(CreditsPurchase.buttonTitle, symbol: "creditcard") { open() }
    }

    /// 화면 그리기만(시험·캡처가 직접 부른다).
    func show(_ u: PetUsage) {
        usageScreenShown = true
        let host = state.contentHost
        for v in host.subviews { v.removeFromSuperview() }
        var fields: [(String, String)] = []
        if let a = u.allowance, a > 0 {
            fields.append(("남은 크레딧", "\(HubFormat.number(u.remaining)) / \(HubFormat.number(a))"))
        } else {
            fields.append(("남은 크레딧", HubFormat.number(u.remaining)))
        }
        if let plan = u.planID, !plan.isEmpty { fields.append(("요금제", plan)) }
        if let p = u.period, !p.isEmpty { fields.append(("주기", p)) }
        if let r = HubFormat.date(u.resetAt) { fields.append(("다시 채워지는 때", r)) }
        if let used = u.lightChatUsed, let cap = u.lightChatCap, cap > 0 {
            fields.append(("가벼운 대화", "\(HubFormat.number(used)) / \(HubFormat.number(cap))"))
        }
        if let b = u.blockReason {
            fields.append(("지금은", ErrorText.blockReason(b)))
        } else if u.exhausted {
            fields.append(("지금은", "크레딧을 모두 썼어요."))
        } else if u.lowBalance {
            fields.append(("지금은", "크레딧이 얼마 안 남았어요."))
        }
        var actions: [NSView] = []
        if let charge = chargeButton(for: u) { actions.append(charge) }
        actions += [
            HubKit.secondaryButton("새로고침", symbol: "arrow.clockwise") { [weak self] in self?.reload() },
            HubKit.secondaryButton("사용 내역", symbol: "list.bullet") { [weak self] in self?.showLedger(next: nil) },
            HubKit.secondaryButton("요금제 보기", symbol: "square.stack") { [weak self] in self?.showPlans() },
        ]
        let detail = HubDetailView(title: "사용량", fields: fields, actions: actions)
        HubKit.pin(detail, in: host)
        state.show(.content)
    }
}
