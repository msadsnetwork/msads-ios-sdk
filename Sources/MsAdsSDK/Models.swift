import Foundation

/// Settings for `MsAds.initialize`.
public struct MsAdsConfig {
    /// true = server test creatives ("TEST AD"), never billed. Use it until your app is approved.
    public var testMode: Bool
    /// true for apps made for children: no IDFA is sent and personalised ads are off.
    public var childDirected: Bool
    public var debugLogging: Bool
    public var baseURL: URL
    public init(testMode: Bool = false, childDirected: Bool = false, debugLogging: Bool = false,
                baseURL: URL = URL(string: "https://msadsnetwork.com")!) {
        self.testMode = testMode; self.childDirected = childDirected; self.debugLogging = debugLogging; self.baseURL = baseURL
    }
}

public struct MSAdsSize: Equatable {
    public let width: Int, height: Int
    public init(width: Int, height: Int) { self.width = width; self.height = height }
    public static let banner = MSAdsSize(width: 320, height: 50)
    public static let largeBanner = MSAdsSize(width: 320, height: 100)
    public static let mediumRectangle = MSAdsSize(width: 300, height: 250)
    public static let leaderboard = MSAdsSize(width: 728, height: 90)
}

public struct MSAdsRewardResult: Equatable {
    public let granted: Bool, transactionId: String?, reason: String?
}

/// One ad answer from /sdk/v1/ad (same fields the Android SDK reads).
struct MSAdsAd {
    let json: [String: Any]
    let format: String, html: String?, clickURL: String?
    let width: Int, height: Int, test: Bool
    let rewardDurationSec: Int, rewardType: String, rewardAmount: Int, rewardToken: String?
    let loadedAt: Date, ttl: TimeInterval
    private(set) var impFired = false, clickFired = false

    init(json: [String: Any], now: Date = Date()) {
        func str(_ k: String, _ o: [String: Any]? = nil) -> String? {
            guard let s = (o ?? json)[k] as? String, !s.isEmpty, s != "null" else { return nil }; return s
        }
        func int(_ k: String, _ d: Int, _ o: [String: Any]? = nil) -> Int { ((o ?? json)[k] as? NSNumber)?.intValue ?? d }
        self.json = json
        format = str("format") ?? ""; html = str("adm"); clickURL = str("click_url")
        width = int("w", 0); height = int("h", 0); test = int("test", 0) == 1
        rewardDurationSec = int("reward_duration", test ? 5 : 15)
        let reward = json["reward"] as? [String: Any]
        rewardType = reward.flatMap { str("type", $0) } ?? "reward"
        rewardAmount = reward.map { int("amount", 1, $0) } ?? 1
        rewardToken = reward.flatMap { str("token", $0) }
        loadedAt = now; ttl = TimeInterval(int("ttl", 1800))
    }

    func expired(now: Date = Date()) -> Bool { now.timeIntervalSince(loadedAt) > ttl }

    /// Only https trackers are fired.
    func trackers(_ key: String) -> [String] { (json[key] as? [Any] ?? []).compactMap { $0 as? String }.filter { $0.hasPrefix("https://") } }

    mutating func fireImpression() {
        guard !impFired else { return }; impFired = true
        trackers("imp_trackers").forEach(Net.ping); MsAds.track("ad_impression", ["format": format])
    }

    mutating func fireClick() {
        if !clickFired { clickFired = true; trackers("click_trackers").forEach(Net.ping) }
        MsAds.track("ad_click", ["format": format])
    }

    func fireComplete() { trackers("complete_trackers").forEach(Net.ping) }

    static func impression(format: String, placementId: String, w: Int, h: Int) -> [String: Any] {
        ["format": format, "placement_id": placementId, "w": w, "h": h,
         "instl": (format == "interstitial" || format == "rewarded") ? 1 : 0, "rwdd": format == "rewarded" ? 1 : 0]
    }
}
