import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Small HTTPS client. Callbacks run on the main queue. Requests are HMAC-signed once a session exists.
enum Net {
    typealias Callback = (_ code: Int, _ json: [String: Any]?, _ error: String?) -> Void
    static var session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 8; c.httpShouldSetCookies = false
        return URLSession(configuration: c)
    }()

    /// Builds the request exactly as sent (exposed for tests).
    static func makeRequest(path: String, body: [String: Any], signed: Bool, appKey: String, base: URL,
                            sessionToken: String?, sessionKey: String?, now: Date = Date(), nonce: String = Signing.nonce()) throws -> URLRequest {
        let raw = try JSONSerialization.data(withJSONObject: body, options: [])
        var r = URLRequest(url: base.appendingPathComponent(String(path.dropFirst())))
        r.httpMethod = "POST"; r.httpBody = raw; r.timeoutInterval = 8
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(appKey, forHTTPHeaderField: "X-MSADS-App-Key")
        if signed, let tok = sessionToken, let sk = sessionKey {
            let ts = String(Int(now.timeIntervalSince1970))
            r.setValue(tok, forHTTPHeaderField: "X-MSADS-Session")
            r.setValue(ts, forHTTPHeaderField: "X-MSADS-Timestamp")
            r.setValue(nonce, forHTTPHeaderField: "X-MSADS-Nonce")
            r.setValue(Signing.sign(sessionKey: sk, ts: ts, nonce: nonce, path: path, body: raw), forHTTPHeaderField: "X-MSADS-Signature")
        }
        return r
    }

    static func post(_ path: String, _ body: [String: Any], signed: Bool, _ cb: @escaping Callback) {
        let st = MsAds.state
        guard let key = st.appKey else { DispatchQueue.main.async { cb(0, nil, "not_initialized") }; return }
        let req: URLRequest
        do {
            req = try makeRequest(path: path, body: body, signed: signed, appKey: key, base: st.config.baseURL,
                                  sessionToken: st.sessionToken, sessionKey: st.sessionKey)
        } catch { DispatchQueue.main.async { cb(0, nil, "encode_error") }; return }
        session.dataTask(with: req) { data, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let json: [String: Any]? = data.flatMap { $0.isEmpty ? nil : (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] }
            MsAds.log("POST \(path) -> \(code)")
            DispatchQueue.main.async { cb(code, json, err.map { String(describing: type(of: $0)) + ": " + $0.localizedDescription }) }
        }.resume()
    }

    /// Fire-and-forget GET for impression / click / completion trackers (https only).
    static func ping(_ url: String) {
        guard url.hasPrefix("https://"), let u = URL(string: url) else { return }
        session.dataTask(with: u).resume()
    }
}
