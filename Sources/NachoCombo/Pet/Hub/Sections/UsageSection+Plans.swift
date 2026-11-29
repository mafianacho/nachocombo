import AppKit
import NachoComboCore

/// 요금제 보기(읽기만): `GET /api/v1/plans`. 구매·변경 요청은 없다. 충전은 「나초타운에서 충전하기」가 주소만 연다(NACHO-1952).
extension UsageSection {
    func showPlans() {
        state.show(.loading)
        callHub({ HubUsageAPI.plans($0, bearer: $1) }) { [weak self] r in
            guard let self = self else { return }
            switch r.flatMap(HubUsageAPI.decodePlans) {
            case let .failure(e): self.state.show(.failed(e.text))
            case let .success(p): self.drawPlans(p)
            }
        }
    }

    /// 화면 그리기만(시험·캡처가 직접 부른다).
    func drawPlans(_ p: HubPlans) {
        let parts = HubKit.scrollingStack()
        let stack = parts.stack
        if let s = p.subscriptionText { stack.addArrangedSubview(HubKit.label("내 구독: \(s)", color: PetTheme.secondary)) }
        if p.plans.isEmpty { stack.addArrangedSubview(HubKit.label("보여 줄 요금제가 없어요.", color: PetTheme.secondary)) }
        for plan in p.plans {
            let row = HubRow(title: plan.label + (plan.isCurrent ? " · 내 요금제" : ""), subtitle: plan.allowanceText, trailing: plan.priceText, symbol: plan.isCurrent ? "checkmark.circle" : "square.stack")
            stack.addArrangedSubview(row)
            HubKit.fill(stack, [row])
        }
        if let url = ctx.creditsURL, CreditsPurchase.packsEnabled(config) {
            stack.addArrangedSubview(HubKit.secondaryButton(CreditsPurchase.buttonTitle, symbol: "creditcard") { [weak self] in self?.ctx.openURL(url) })
        }
        place(subScreen(title: "요금제", body: parts.scroll))
    }
}
