import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_consent_service.dart';

class AdInterstitialService {
  AdInterstitialService._();

  static InterstitialAd? _ad;

  static bool _isLoading = false;
  static bool _isShowing = false;

  static DateTime? _lastShownAt;
  static DateTime? _loadedAt;

  static const Duration _cooldown = Duration(minutes: 2);

  static const bool _useProductionAds = bool.fromEnvironment(
    'PRODUCTION_ADS',
    defaultValue: false,
  );

  static String get _adUnitId =>
      kReleaseMode && _useProductionAds
          ? 'ca-app-pub-9221967299206056/4492625683'
          : 'ca-app-pub-3940256099942544/1033173712';

  static bool get _isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void preload() {
    if (!_isSupported ||
        !AdConsentService.canRequestAds ||
        _isLoading ||
        _isShowing ||
        _ad != null) {
      return;
    }

    _isLoading = true;

    debugPrint('INTERSTITIAL: loading');

    InterstitialAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _ad = ad;
          _loadedAt = DateTime.now();

          debugPrint('INTERSTITIAL: loaded');
        },
        onAdFailedToLoad: (error) {
          _isLoading = false;
          _ad = null;

          debugPrint('INTERSTITIAL: load failed $error');
        },
      ),
    ).catchError((Object error) {
      _isLoading = false;
      debugPrint('INTERSTITIAL: load error $error');
    });
  }

  static Future<void> showIfReady() async {
    if (!_isSupported ||
        !AdConsentService.canRequestAds ||
        _isShowing) {
      return;
    }

    final now = DateTime.now();

    if (_lastShownAt != null &&
        now.difference(_lastShownAt!) < _cooldown) {
      debugPrint('INTERSTITIAL: cooldown active');
      return;
    }

    if (_loadedAt != null &&
        now.difference(_loadedAt!) >=
            const Duration(minutes: 55)) {
      _ad?.dispose();
      _ad = null;
      _loadedAt = null;
    }

    final ad = _ad;

    if (ad == null) {
      debugPrint('INTERSTITIAL: not ready');
      preload();
      return;
    }

    _ad = null;
    _loadedAt = null;
    _isShowing = true;

    final completer = Completer<void>();

    void finish() {
      if (completer.isCompleted) return;

      _isShowing = false;
      ad.dispose();
      completer.complete();
      preload();
    }

    ad.fullScreenContentCallback =
        FullScreenContentCallback<InterstitialAd>(
          onAdShowedFullScreenContent: (ad) {
            _lastShownAt = DateTime.now();
            debugPrint('INTERSTITIAL: shown');
          },
          onAdDismissedFullScreenContent: (ad) {
            debugPrint('INTERSTITIAL: dismissed');
            finish();
          },
          onAdFailedToShowFullScreenContent: (ad, error) {
            debugPrint('INTERSTITIAL: show failed $error');
            finish();
          },
        );

    try {
      await ad.show();
    } catch (error) {
      debugPrint('INTERSTITIAL: error $error');
      finish();
    }

    await completer.future;
  }
}