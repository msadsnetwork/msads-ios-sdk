import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AdSupport)
import AdSupport
#endif
#if canImport(AppTrackingTransparency)
import AppTrackingTransparency
#endif

/// Device / app fields for the request. The server decides validity; the SDK only reports what it sees.
/// IDFA is sent only when the app already has App Tracking Transparency permission (the SDK never prompts).
enum Device {
    static let installIdKey = "msads_sdk.install_id"

    static func installId(_ defaults: UserDefaults = .standard) -> String {
        if let v = defaults.string(forKey: installIdKey) { return v }
        let v = UUID().uuidString.lowercased(); defaults.set(v, forKey: installIdKey); return v
    }

    static func idfa(childDirected: Bool) -> (lmt: Int, ifa: String?) {
        if childDirected { return (1, nil) }
        #if canImport(AppTrackingTransparency) && canImport(AdSupport) && !os(macOS)
        if #available(iOS 14, *) {
            guard ATTrackingManager.trackingAuthorizationStatus == .authorized else { return (1, nil) }
        }
        let id = ASIdentifierManager.shared().advertisingIdentifier.uuidString
        return id == "00000000-0000-0000-0000-000000000000" ? (1, nil) : (0, id)
        #else
        return (1, nil)
        #endif
    }

    static func json(childDirected: Bool) -> [String: Any] {
        let install = installId()
        var d: [String: Any] = ["os": "ios", "language": Locale.current.languageCode ?? "", "connectiontype": 0,
                                "install_id": install, "ext": ["msads": ["install_id": install, "emu": isSimulator ? 1 : 0]]]
        #if canImport(UIKit) && !os(watchOS)
        let s = UIScreen.main
        d["make"] = "Apple"; d["model"] = modelIdentifier; d["osv"] = UIDevice.current.systemVersion
        d["devicetype"] = UIDevice.current.userInterfaceIdiom == .pad ? 5 : 4
        d["w"] = Int(s.nativeBounds.width); d["h"] = Int(s.nativeBounds.height); d["pxratio"] = Double(s.scale)
        #endif
        let (lmt, ifa) = idfa(childDirected: childDirected)
        d["lmt"] = lmt
        if let ifa = ifa { d["ifa"] = ifa }
        return d
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    static var modelIdentifier: String {
        var u = utsname(); uname(&u)
        return withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
}

enum Payloads {
    static func base(config: MsAdsConfig, bundle: Bundle = .main) -> [String: Any] {
        let ver = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        return ["sdk": ["ver": MsAds.version, "platform": "ios"],
                "app": ["bundle": bundle.bundleIdentifier ?? "", "ver": ver],
                "device": Device.json(childDirected: config.childDirected),
                "regs": ["coppa": config.childDirected ? 1 : 0],
                "test": config.testMode ? 1 : 0]
    }
}
