Pod::Spec.new do |s|
  s.name         = 'MsAdsSDK'
  s.version      = '0.1.0'
  s.summary      = 'MS Ads Network iOS SDK: banner, interstitial and rewarded ads.'
  s.homepage     = 'https://docs.msadsnetwork.com/publishers/app-sdk.html'
  s.license      = { :type => 'Apache-2.0', :file => 'LICENSE' }
  s.author       = { 'MS Ads Network' => 'partner@msadsnetwork.com' }
  # Repo does not exist yet: needs Uzair's OK to create github.com/msadsnetwork/msads-ios-sdk and tag v0.1.0.
  s.source       = { :git => 'https://github.com/msadsnetwork/msads-ios-sdk.git', :tag => "v#{s.version}" }
  s.ios.deployment_target = '13.0'
  s.swift_version = '5.7'
  s.source_files = 'Sources/MsAdsSDK/**/*.swift'
  s.frameworks   = 'UIKit', 'WebKit'
  s.weak_frameworks = 'AdSupport', 'AppTrackingTransparency'
end
