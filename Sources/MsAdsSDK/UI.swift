#if canImport(UIKit) && canImport(WebKit)
import UIKit
import WebKit

/// Override only what you need. Called on the main thread.
open class MSAdsListener {
    public init() {}
    open func onAdLoaded() {}
    open func onAdFailedToLoad(_ error: String) {}
    open func onAdShown() {}
    open func onAdClicked() {}
    open func onAdClosed() {}
}

open class MSAdsRewardedListener: MSAdsListener {
    /// The user watched the ad to the end. Give an in-app reward only (coins, lives, hints). Never cash.
    open func onUserEarnedReward(amount: Int, type: String) {}
    /// Server answer for the reward (use your S2S callback as the source of truth for valuable rewards).
    open func onRewardVerified(_ result: MSAdsRewardResult) {}
}

/// WKWebView that renders `adm` and sends taps to Safari instead of navigating in place.
final class AdWebView: WKWebView, WKNavigationDelegate {
    var onClick: (() -> Void)?, onLoaded: (() -> Void)?
    init() {
        let c = WKWebViewConfiguration(); c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        super.init(frame: .zero, configuration: c)
        navigationDelegate = self; scrollView.isScrollEnabled = false; isOpaque = false; backgroundColor = .clear
    }
    required init?(coder: NSCoder) { nil }
    func load(html: String) {
        loadHTMLString("<!doctype html><html><head><meta name=viewport content='width=device-width,initial-scale=1'><style>html,body{margin:0;padding:0;overflow:hidden}</style></head><body>\(html)</body></html>",
                       baseURL: URL(string: "https://msadsnetwork.com/"))
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { onLoaded?() }
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if a.navigationType == .linkActivated || a.targetFrame == nil, let u = a.request.url, u.scheme?.hasPrefix("http") == true {
            onClick?(); UIApplication.shared.open(u); decisionHandler(.cancel); return
        }
        decisionHandler(.allow)
    }
}

/// Banner view. The impression is counted once, when at least 50% of the banner is on screen.
public final class MSAdsBannerView: UIView {
    public var adUnitId = ""
    public var adSize: MSAdsSize = .banner
    public weak var listener: MSAdsListener?
    private var web: AdWebView?, ad: MSAdsAd?, pageReady = false, timer: Timer?

    public func loadAd() {
        MsAds.requestAd(format: "banner", placementId: adUnitId, w: adSize.width, h: adSize.height) { [weak self] a, err in
            guard let self = self else { return }
            guard let a = a, let html = a.html else { self.listener?.onAdFailedToLoad(err ?? "no_fill"); return }
            self.show(a, html)
        }
    }

    private func show(_ a: MSAdsAd, _ html: String) {
        destroy(); ad = a; pageReady = false
        let w = AdWebView()
        w.onClick = { [weak self] in self?.ad?.fireClick(); self?.listener?.onAdClicked() }
        w.onLoaded = { [weak self] in self?.pageReady = true; self?.checkVisible() }
        w.translatesAutoresizingMaskIntoConstraints = false
        addSubview(w)
        NSLayoutConstraint.activate([w.centerXAnchor.constraint(equalTo: centerXAnchor), w.centerYAnchor.constraint(equalTo: centerYAnchor),
                                     w.widthAnchor.constraint(equalToConstant: CGFloat(adSize.width)), w.heightAnchor.constraint(equalToConstant: CGFloat(adSize.height))])
        web = w; w.load(html: html)
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.checkVisible() }
        listener?.onAdLoaded()
    }

    private func checkVisible() {
        guard ad != nil, !(ad!.impFired), pageReady, let win = window, !isHidden, alpha > 0, bounds.width > 0 else { return }
        let r = convert(bounds, to: win).intersection(win.bounds)
        if !r.isNull, r.width * r.height * 2 >= bounds.width * bounds.height {
            ad?.fireImpression(); listener?.onAdShown(); timer?.invalidate(); timer = nil
        }
    }

    public func destroy() { timer?.invalidate(); timer = nil; web?.removeFromSuperview(); web = nil; ad = nil }
    public override var intrinsicContentSize: CGSize { CGSize(width: adSize.width, height: adSize.height) }
}

/// Full-screen controller shared by interstitial and rewarded.
final class MSAdsFullscreenViewController: UIViewController {
    private var ad: MSAdsAd
    private let rewarded: Bool
    var onShown: (() -> Void)?, onClick: (() -> Void)?, onCompleted: (() -> Void)?, onClosed: (() -> Void)?
    private let close = UIButton(type: .system)
    private var remaining = 0, timer: Timer?, completed = false

    init(ad: MSAdsAd, rewarded: Bool) {
        self.ad = ad; self.rewarded = rewarded
        super.init(nibName: nil, bundle: nil); modalPresentationStyle = .fullScreen
    }
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad(); view.backgroundColor = .black
        let w = AdWebView(); w.frame = view.bounds; w.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        w.onClick = { [weak self] in self?.ad.fireClick(); self?.onClick?() }
        view.addSubview(w); w.load(html: ad.html ?? "")
        close.setTitleColor(.white, for: .normal); close.backgroundColor = UIColor(white: 0, alpha: 0.6); close.layer.cornerRadius = 16
        close.frame = CGRect(x: view.bounds.width - 120, y: 48, width: 104, height: 32); close.autoresizingMask = [.flexibleLeftMargin]
        close.addTarget(self, action: #selector(tapClose), for: .touchUpInside); view.addSubview(close)
        remaining = rewarded ? ad.rewardDurationSec : 0
        refreshClose()
        if remaining > 0 {
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                self.remaining -= 1; self.refreshClose()
                if self.remaining <= 0 { self.timer?.invalidate(); self.finish() }
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); ad.fireImpression(); onShown?() }

    private func refreshClose() {
        close.isEnabled = remaining <= 0
        close.setTitle(remaining > 0 ? "Reward in \(remaining)s" : "Close ✕", for: .normal)
    }

    private func finish() { guard !completed else { return }; completed = true; ad.fireComplete(); onCompleted?() }

    @objc private func tapClose() {
        guard remaining <= 0 else { return }
        if !rewarded { finish() }
        dismiss(animated: true) { [onClosed] in onClosed?() }
    }
}

/// Full-screen interstitial. Show it at natural breaks (between levels), never on app launch or exit.
public final class MSAdsInterstitial {
    public var adUnitId = ""
    public weak var listener: MSAdsListener?
    private var ad: MSAdsAd?
    public init() {}
    public func loadAd() {
        MsAds.requestAd(format: "interstitial", placementId: adUnitId, w: 320, h: 480) { [weak self] a, err in
            guard let a = a, a.html != nil else { self?.listener?.onAdFailedToLoad(err ?? "no_fill"); return }
            self?.ad = a; self?.listener?.onAdLoaded()
        }
    }
    public var isLoaded: Bool { ad.map { !$0.expired() } ?? false }
    public func show(from vc: UIViewController) {
        guard let a = ad, !a.expired() else { listener?.onAdFailedToLoad("not_loaded"); return }
        ad = nil
        let f = MSAdsFullscreenViewController(ad: a, rewarded: false)
        f.onShown = { [weak self] in self?.listener?.onAdShown() }; f.onClick = { [weak self] in self?.listener?.onAdClicked() }
        f.onClosed = { [weak self] in self?.listener?.onAdClosed() }
        vc.present(f, animated: true)
    }
}

/// Rewarded ad. Policy: in-app rewards only (coins, lives, hints, features). Cash or withdrawable rewards are not allowed.
public final class MSAdsRewarded {
    public var adUnitId = ""
    public weak var listener: MSAdsRewardedListener?
    /// Passed to your S2S callback as user_id / custom_data.
    public var userId: String?, customData: String?
    private var ad: MSAdsAd?
    public init() {}
    public func loadAd() {
        MsAds.requestAd(format: "rewarded", placementId: adUnitId, w: 320, h: 480) { [weak self] a, err in
            guard let a = a, a.html != nil else { self?.listener?.onAdFailedToLoad(err ?? "no_fill"); return }
            self?.ad = a; self?.listener?.onAdLoaded()
        }
    }
    public var isLoaded: Bool { ad.map { !$0.expired() } ?? false }
    public func show(from vc: UIViewController) {
        guard let a = ad, !a.expired() else { listener?.onAdFailedToLoad("not_loaded"); return }
        ad = nil
        let f = MSAdsFullscreenViewController(ad: a, rewarded: true)
        f.onShown = { [weak self] in self?.listener?.onAdShown() }; f.onClick = { [weak self] in self?.listener?.onAdClicked() }
        f.onCompleted = { [weak self] in
            guard let self = self else { return }
            MsAds.track("rewarded_complete", ["format": "rewarded"])
            self.listener?.onUserEarnedReward(amount: a.rewardAmount, type: a.rewardType)
            MsAds.reportReward(a, userId: self.userId, customData: self.customData) { [weak self] r in self?.listener?.onRewardVerified(r) }
        }
        f.onClosed = { [weak self] in self?.listener?.onAdClosed() }
        vc.present(f, animated: true)
    }
}
#endif
