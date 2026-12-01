import XCTest
@testable import MsAdsSDK

final class SigningTests: XCTestCase {
    func testEmptyHash() {
        XCTAssertEqual(Signing.sha256Hex(Data()), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    }
    /// Same vector as the Android SigningTest, produced with the server's PHP formula.
    func testServerVector() {
        XCTAssertEqual(Signing.sign(sessionKey: "sk_test_session_key", ts: "1764601200", nonce: "abcDEF0123456789abcDEF0123456789",
                                    path: "/sdk/v1/ad", body: Data("{\"test\":1}".utf8)),
                       "e295554cf1e291b60cb4250560b1a34d241285411b4ae2549db98489da3ca409")
    }
    func testLongKeyAndBody() { // RFC 4231 case 6 (key > block size)
        let key = Data(repeating: 0xaa, count: 131)
        XCTAssertEqual(Signing.hmacHex(key: key, message: Data("Test Using Larger Than Block-Size Key - Hash Key First".utf8)),
                       "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54")
    }
    func testNonce() { let n = Signing.nonce(); XCTAssertEqual(n.count, 32); XCTAssertTrue(n.allSatisfy { $0.isLetter || $0.isNumber }) }
}

final class RequestTests: XCTestCase {
    func testSignedHeaders() throws {
        let r = try Net.makeRequest(path: "/sdk/v1/ad", body: ["test": 1], signed: true, appKey: "msapp_x",
                                    base: URL(string: "https://example.test")!, sessionToken: "tok", sessionKey: "sk_test_session_key",
                                    now: Date(timeIntervalSince1970: 1764601200), nonce: "abcDEF0123456789abcDEF0123456789")
        XCTAssertEqual(r.url?.absoluteString, "https://example.test/sdk/v1/ad")
        XCTAssertEqual(r.value(forHTTPHeaderField: "X-MSADS-App-Key"), "msapp_x")
        XCTAssertEqual(r.value(forHTTPHeaderField: "X-MSADS-Session"), "tok")
        XCTAssertEqual(r.value(forHTTPHeaderField: "X-MSADS-Signature"), "e295554cf1e291b60cb4250560b1a34d241285411b4ae2549db98489da3ca409")
    }
    func testUnsignedHasNoSignature() throws {
        let r = try Net.makeRequest(path: "/sdk/v1/init", body: [:], signed: false, appKey: "k", base: URL(string: "https://e.test")!,
                                    sessionToken: nil, sessionKey: nil)
        XCTAssertNil(r.value(forHTTPHeaderField: "X-MSADS-Signature"))
    }
    func testBasePayload() {
        let p = Payloads.base(config: MsAdsConfig(testMode: true, childDirected: true))
        XCTAssertEqual((p["sdk"] as? [String: Any])?["platform"] as? String, "ios")
        XCTAssertEqual(p["test"] as? Int, 1)
        XCTAssertEqual((p["regs"] as? [String: Any])?["coppa"] as? Int, 1)
        XCTAssertNil((p["device"] as? [String: Any])?["ifa"])
    }
}

final class AdParseTests: XCTestCase {
    func testBanner() {
        let a = MSAdsAd(json: ["fill": 1, "format": "banner", "adm": "<div>ad</div>", "w": 320, "h": 50, "test": 1, "ttl": 600,
                               "imp_trackers": ["https://t.test/i", "http://insecure.test/i"]])
        XCTAssertEqual(a.html, "<div>ad</div>"); XCTAssertEqual(a.width, 320); XCTAssertTrue(a.test); XCTAssertFalse(a.expired())
        XCTAssertEqual(a.trackers("imp_trackers"), ["https://t.test/i"])
    }
    func testRewardDefaults() {
        let t = MSAdsAd(json: ["format": "rewarded", "adm": "x", "test": 1])
        XCTAssertEqual(t.rewardDurationSec, 5); XCTAssertEqual(t.rewardType, "reward"); XCTAssertEqual(t.rewardAmount, 1); XCTAssertNil(t.rewardToken)
        let l = MSAdsAd(json: ["format": "rewarded", "adm": "x", "reward": ["type": "coins", "amount": 50, "token": "rt_1"]])
        XCTAssertEqual(l.rewardDurationSec, 15); XCTAssertEqual(l.rewardType, "coins"); XCTAssertEqual(l.rewardAmount, 50); XCTAssertEqual(l.rewardToken, "rt_1")
    }
    func testNullStrings() { let a = MSAdsAd(json: ["adm": "", "click_url": "null"]); XCTAssertNil(a.html); XCTAssertNil(a.clickURL) }
    func testExpiry() { let a = MSAdsAd(json: ["ttl": 10], now: Date(timeIntervalSince1970: 0)); XCTAssertTrue(a.expired(now: Date(timeIntervalSince1970: 11))) }
    func testImpressionObject() {
        let i = MSAdsAd.impression(format: "rewarded", placementId: "P1", w: 320, h: 480)
        XCTAssertEqual(i["instl"] as? Int, 1); XCTAssertEqual(i["rwdd"] as? Int, 1)
    }
}
