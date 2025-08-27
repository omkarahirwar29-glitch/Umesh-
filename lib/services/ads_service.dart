import 'dart:io';

import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdsService {
  String get bannerAdUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-3940256099942544/6300978111'; // test
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/2934735716'; // test
    }
    return '';
  }

  String get interstitialAdUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-3940256099942544/1033173712'; // test
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/4411468910'; // test
    }
    return '';
  }

  String get rewardedAdUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-3940256099942544/5224354917'; // test
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/1712485313'; // test
    }
    return '';
  }

  BannerAd createBannerAd({AdSize size = AdSize.banner}) {
    return BannerAd(
      size: size,
      adUnitId: bannerAdUnitId,
      listener: const BannerAdListener(),
      request: const AdRequest(),
    );
  }

  InterstitialAd? _interstitialAd;
  bool _isShowingInterstitial = false;

  Future<void> loadInterstitial() async {
    await InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitialAd = ad,
        onAdFailedToLoad: (_) => _interstitialAd = null,
      ),
    );
  }

  Future<void> maybeShowInterstitial() async {
    if (_isShowingInterstitial) return;
    final ad = _interstitialAd;
    if (ad == null) {
      await loadInterstitial();
      return;
    }
    _isShowingInterstitial = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        _isShowingInterstitial = false;
        loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
        _isShowingInterstitial = false;
      },
    );
    ad.show();
  }

  RewardedAd? _rewardedAd;

  Future<void> loadRewarded() async {
    await RewardedAd.load(
      adUnitId: rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewardedAd = ad,
        onAdFailedToLoad: (_) => _rewardedAd = null,
      ),
    );
  }

  Future<void> showRewarded({required void Function(AdWithoutView, RewardItem) onEarned}) async {
    var ad = _rewardedAd;
    if (ad == null) {
      await loadRewarded();
      ad = _rewardedAd;
    }
    if (ad == null) return;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        loadRewarded();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _rewardedAd = null;
      },
    );
    await ad.show(onUserEarnedReward: onEarned);
  }
}

