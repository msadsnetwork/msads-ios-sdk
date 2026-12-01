# MS Ads Network iOS SDK (0.1.0-dev, STAGING — not published)

Swift port of the MS Ads Android SDK 0.1.0 (`com.msads.sdk`): banner, interstitial, rewarded (+ S2S reward callback),
same `/sdk/v1/{init,events,ad,verify,reward}` endpoints and the same HMAC request signing.

## Install (once published)
- **Swift Package Manager:** `https://github.com/msadsnetwork/msads-ios-sdk` (repo not created yet), product `MsAdsSDK`.
- **CocoaPods:** `pod 'MsAdsSDK', '~> 0.1'` (podspec in this folder; trunk push not done).

## Quick start
```swift
MsAds.initialize(appKey: "msapp_your_app_key_here_000", config: MsAdsConfig(testMode: true))
let banner = MSAdsBannerView(); banner.adUnitId = "BANNER_UNIT_CODE"; banner.adSize = .banner; banner.loadAd()
let rewarded = MSAdsRewarded(); rewarded.adUnitId = "REWARDED_UNIT_CODE"; rewarded.listener = myListener; rewarded.loadAd()
rewarded.show(from: self)   // onUserEarnedReward -> in-app reward only, never cash
```
See `Examples/SampleApp/` (XcodeGen `project.yml`; CI builds it) (buttons: load/show banner, interstitial, rewarded, debug panel).

## Privacy
- IDFA is read only if the app already has App Tracking Transparency permission; the SDK never prompts.
- `childDirected: true` sends no IDFA and sets `regs.coppa=1`.
- Apps still need a Privacy Manifest (`PrivacyInfo.xcprivacy`) before App Store submission — TODO.

## Status
| Part | State |
|---|---|
| Core (signing, payloads, ad parsing, networking) | Built + 12 XCTest cases pass on Linux (Swift 6.0.3) |
| UIKit/WebKit layer (`UI.swift`) | Written, **not compiled yet** — needs Xcode on a Mac |
| Server | `/sdk/v1/*` live; panel accepts `platform=ios`; but `OwnershipVerifier` only auto-verifies **android** — iOS apps must use account proof (manual review) |
| Missing | Xcode build + device QA, PrivacyInfo.xcprivacy, SKAdNetwork IDs, OM SDK/MRAID, GitHub repo + tag, CocoaPods trunk |
