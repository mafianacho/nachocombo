import Foundation

// NACHO-1952: 크레딧이 모자랄 때 "나초타운에서 충전하기"로 구매 페이지를 연다.
// 앱은 결제를 하지 않는다: 결제 API를 부르지 않고 기본 브라우저로 **주소만** 연다. 주소에는 토큰·개인정보를 넣지 않는다.

public enum CreditsPurchase {
    public static let buttonTitle = "나초타운에서 충전하기"
    public static let rechargedText = "충전됐어요. 이제 이어서 쓸 수 있어요."
    /// 브라우저에서 돌아왔을 때 사용량을 다시 읽는 최소 간격(초).
    public static let minRefreshInterval: TimeInterval = 5
    /// "충전됐어요" 안내를 채팅에 두는 시간(초).
    public static let rechargedNoticeSeconds: TimeInterval = 120

    /// 구매 페이지 주소. 운영 서버면 정해진 주소, 개발·사용자 지정 서버면 설정값(`customCreditsURL`). 없거나 올바르지 않으면 nil(버튼 숨김).
    public static func url(settings: PetSettings) -> URL? {
        let raw = settings.serverMode == .production ? PetSettings.productionCreditsURL : settings.customCreditsURL
        guard case var .success(c) = URLCheck.components(raw) else { return nil }
        c.queryItems = [URLQueryItem(name: "from", value: "nachocombo")]
        return c.url
    }

    /// 충전으로 풀리는 부족 상태(크레딧을 다 씀). 다른 한도(큰 일 한도·무료 전화 등)는 충전으로 풀리지 않는다.
    public static func isShort(_ u: PetUsage) -> Bool {
        if u.blockReason == "credits_exhausted" { return true }
        if u.blockReason != nil { return false }
        return u.exhausted || u.remaining <= 0
    }

    /// 부족하거나 거의 없다(사용량 화면에서 버튼을 눈에 띄게).
    public static func isLow(_ u: PetUsage) -> Bool { isShort(u) || u.lowBalance }

    /// 서버가 크레딧 팩 판매를 끄면(`credit_packs_enabled=false`) 숨긴다. 필드가 없거나 설정을 못 읽었으면 보이는 쪽.
    public static func packsEnabled(_ config: PetClientConfig?) -> Bool { config?.creditPacksEnabled != false }

    public static func showsButton(usage: PetUsage, config: PetClientConfig?) -> Bool {
        isShort(usage) && packsEnabled(config)
    }

    /// 이전에 부족했고 지금은 충분하다.
    public static func recharged(before: PetUsage?, after: PetUsage) -> Bool {
        guard let b = before else { return false }
        return isShort(b) && !isShort(after)
    }

    public static func mayRefresh(last: Date?, now: Date) -> Bool {
        guard let l = last else { return true }
        return now.timeIntervalSince(l) >= minRefreshInterval
    }
}
