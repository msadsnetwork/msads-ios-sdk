// Minimal UIKit sample. Create an iOS App target in Xcode, add this package (File > Add Package Dependencies > local path),
// replace the default ViewController with this file, and set the keys below from the publisher panel (Apps > SDK setup).
import UIKit
import MsAdsSDK

final class ViewController: UIViewController {
    private let banner = MSAdsBannerView()
    private let interstitial = MSAdsInterstitial()
    private let rewarded = MSAdsRewarded()
    private let listener = Log()
    private let rewardListener = RewardLog()

    override func viewDidLoad() {
        super.viewDidLoad(); view.backgroundColor = .systemBackground
        MsAds.initialize(appKey: "msapp_your_app_key_here_000", config: MsAdsConfig(testMode: true, debugLogging: true)) { status, err in
            print("MS Ads init:", status ?? "-", err ?? "")
        }
        banner.adUnitId = "BANNER_UNIT_CODE"; banner.adSize = .banner; banner.listener = listener
        banner.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(banner)
        NSLayoutConstraint.activate([banner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                                     banner.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
                                     banner.widthAnchor.constraint(equalToConstant: 320), banner.heightAnchor.constraint(equalToConstant: 50)])
        interstitial.adUnitId = "INTERSTITIAL_UNIT_CODE"; interstitial.listener = listener
        rewarded.adUnitId = "REWARDED_UNIT_CODE"; rewarded.listener = rewardListener; rewarded.userId = "demo-user-1"

        let stack = UIStackView(arrangedSubviews: [
            button("Load banner") { [weak self] in self?.banner.loadAd() },
            button("Load interstitial") { [weak self] in self?.interstitial.loadAd() },
            button("Show interstitial") { [weak self] in guard let s = self else { return }; s.interstitial.show(from: s) },
            button("Load rewarded") { [weak self] in self?.rewarded.loadAd() },
            button("Show rewarded") { [weak self] in guard let s = self else { return }; s.rewarded.show(from: s) },
            button("Debug panel") { [weak self] in
                let a = UIAlertController(title: "MS Ads debug panel", message: MsAds.debugInfo(), preferredStyle: .alert)
                a.addAction(UIAlertAction(title: "OK", style: .default)); self?.present(a, animated: true)
            },
        ])
        stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: view.centerXAnchor), stack.centerYAnchor.constraint(equalTo: view.centerYAnchor)])
    }

    private func button(_ title: String, _ action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system); b.setTitle(title, for: .normal)
        b.addAction(UIAction { _ in action() }, for: .touchUpInside); return b
    }
}

final class Log: MSAdsListener {
    override func onAdLoaded() { print("loaded") }
    override func onAdFailedToLoad(_ e: String) { print("failed:", e) }
    override func onAdShown() { print("shown") }
}

final class RewardLog: MSAdsRewardedListener {
    override func onUserEarnedReward(amount: Int, type: String) { print("reward:", amount, type) } // in-app reward only
    override func onRewardVerified(_ r: MSAdsRewardResult) { print("server reward:", r) }
}
