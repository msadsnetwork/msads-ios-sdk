import Foundation

/// MS Ads Network iOS SDK entry point (port of the Android SDK 0.1.0 API).
///
///     MsAds.initialize(appKey: "msapp_xxxxxxxxxxxxxxxxxxxxxxxx", config: MsAdsConfig(testMode: true))
///
/// Get the app key in the publisher panel: Apps → SDK setup & verification.
public enum MsAds {
    public static let version = "0.1.0-dev"

    struct State {
        var appKey: String?
        var config = MsAdsConfig()
        var sessionToken: String?, sessionKey: String?
        var sessionId = UUID().uuidString.lowercased()
        var status: String?, challengeCode: String?
        var adsEnabled = false
    }
    private static let lock = NSLock()
    private static var _state = State()
    static var state: State { lock.lock(); defer { lock.unlock() }; return _state }
    static func update(_ f: (inout State) -> Void) { lock.lock(); f(&_state); lock.unlock() }

    public static var status: String? { state.status }
    public static var challengeCode: String? { state.challengeCode }
    public static var adsEnabled: Bool { state.adsEnabled }

    /// `completion(status, error)`; error is non-nil when init failed. Called on the main queue.
    public static func initialize(appKey: String, config: MsAdsConfig = MsAdsConfig(),
                                  completion: ((String?, String?) -> Void)? = nil) {
        update { $0.appKey = appKey.trimmingCharacters(in: .whitespacesAndNewlines); $0.config = config }
        Net.post("/sdk/v1/init", Payloads.base(config: config), signed: false) { code, json, err in
            if code == 200, let j = json {
                func s(_ k: String) -> String? { (j[k] as? String).flatMap { $0.isEmpty || $0 == "null" ? nil : $0 } }
                update {
                    $0.sessionToken = s("session_token"); $0.sessionKey = s("session_key"); $0.status = s("status")
                    $0.adsEnabled = (j["ads_enabled"] as? Bool) ?? false; $0.challengeCode = s("challenge_code")
                }
                log("init ok status=\(state.status ?? "-") ads_enabled=\(state.adsEnabled)")
                track("app_launch")
                completion?(state.status, nil)
            } else {
                log("init failed code=\(code)")
                completion?(nil, err ?? (json?["error"] as? String) ?? "http_\(code)")
            }
        }
    }

    /// Ownership check: paste the one-time token from the panel (Create token) once, e.g. from a debug menu.
    public static func submitVerificationToken(_ token: String, completion: ((Bool, String?) -> Void)? = nil) {
        guard state.appKey != nil else { completion?(false, "not_initialized"); return }
        var body = Payloads.base(config: state.config); body["token"] = token.trimmingCharacters(in: .whitespaces)
        Net.post("/sdk/v1/verify", body, signed: true) { code, json, err in
            completion?(code == 200 && (json?["verified"] as? Bool) == true, err ?? json?["error"] as? String)
        }
    }

    /// Text for a hidden debug menu (status + in-app verification code). Never show it to normal users.
    public static func debugInfo() -> String {
        let s = state
        if s.challengeCode != nil { track("challenge_shown") }
        return "SDK \(version)\nStatus: \(s.status ?? "not initialised")\nAds enabled: \(s.adsEnabled)\nTest mode: \(s.config.testMode)\n\nVerification code: \(s.challengeCode ?? "— (already verified, or bundle mismatch)")"
    }

    /// Measurement event (session_start, level_complete, custom_xxx ...).
    public static func track(_ name: String, _ params: [String: Any] = [:]) {
        let s = state
        guard s.appKey != nil else { return }
        var ev: [String: Any] = ["name": name, "event_id": UUID().uuidString.lowercased(),
                                 "ts": Int(Date().timeIntervalSince1970 * 1000), "session_id": s.sessionId]
        if !params.isEmpty { ev["params"] = params }
        var body = Payloads.base(config: s.config); body["events"] = [ev]
        Net.post("/sdk/v1/events", body, signed: true) { _, _, _ in }
    }

    static func requestAd(format: String, placementId: String, w: Int, h: Int, _ cb: @escaping (MSAdsAd?, String?) -> Void) {
        guard state.appKey != nil else { cb(nil, "not_initialized"); return }
        guard !placementId.isEmpty else { cb(nil, "no_ad_unit_id"); return }
        var body = Payloads.base(config: state.config)
        body["request_id"] = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        body["imp"] = MSAdsAd.impression(format: format, placementId: placementId, w: w, h: h)
        track("ad_request", ["format": format])
        Net.post("/sdk/v1/ad", body, signed: true) { code, json, err in
            if code == 200, let j = json, (j["fill"] as? NSNumber)?.intValue == 1 { cb(MSAdsAd(json: j), nil) }
            else if code == 204 { cb(nil, "no_fill") }
            else { cb(nil, err ?? (json?["error"] as? String) ?? "http_\(code)") }
        }
    }

    static func reportReward(_ ad: MSAdsAd, userId: String?, customData: String?, _ cb: @escaping (MSAdsRewardResult) -> Void) {
        guard let token = ad.rewardToken else { return }
        var body = Payloads.base(config: state.config); body["reward_token"] = token
        if let u = userId { body["user_id"] = String(u.prefix(128)) }
        if let c = customData { body["custom_data"] = String(c.prefix(512)) }
        Net.post("/sdk/v1/reward", body, signed: true) { code, json, err in
            cb(MSAdsRewardResult(granted: code == 200 && (json?["granted"] as? Bool) == true,
                                 transactionId: json?["transaction_id"] as? String, reason: err ?? json?["reason"] as? String))
        }
    }

    static func log(_ m: String) { if state.config.debugLogging { print("[MSAds] " + m) } }
}
