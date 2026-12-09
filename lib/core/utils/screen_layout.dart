import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Threshold separating phones (typically 360-450dp shortestSide) from compact
/// 8"-8.7" tablets (e.g. Realme Pad Mini = 893x533dp -> 533dp shortestSide).
const double kPhoneMaxShortestSide = 500.0;

/// Prevents wide-but-short desktop/web windows (e.g. 1280x480) from being
/// misclassified as rotated phones.
const double kPhoneMaxLongestSide = 960.0;

/// Width breakpoint for compact mobile-portrait layouts across POS & CMS.
const double kCompactMobileBreakpoint = 600.0;

/// Phones are tall and narrow (16:9 = 1.78, 19.5:9 = 2.17, 20:9 = 2.22) while
/// tablets are boxier (4:3 = 1.33, 16:10 = 1.6, 5:3 = 1.67). Realme Pad Mini
/// (1340x800px = 1.675) can report a shortestSide below 500dp when its density
/// is 2.0 or the user enlarges Display Size (e.g. 670x400dp), so aspect ratio
/// is required to keep it from being locked into phone portrait mode.
const double kPhoneMinAspectRatio = 1.72;

/// Maximum logical dp delta per axis attributable to system bars (status bar,
/// navigation bar, display cutout) when comparing a fullscreen app window to
/// the full physical display.
const double kMaxSystemBarDeltaDp = 140.0;

/// Converts [view]'s full physical display size into logical dp, or returns
/// null if display metrics are unavailable.
Size? logicalDisplaySizeFromView(ui.FlutterView view) {
  final display = view.display;
  final displayPhysical = display.size;
  final dpr = display.devicePixelRatio > 0
      ? display.devicePixelRatio
      : view.devicePixelRatio;
  if (displayPhysical.isEmpty || dpr <= 0) return null;
  return Size(displayPhysical.width / dpr, displayPhysical.height / dpr);
}

/// Resolves the best logical [Size] to classify phone vs tablet.
///
/// On Android (especially non-edge-to-edge Android 11/12), persistent system
/// navigation bars crop the Activity window (`viewportSize`). For example, a
/// Realme Pad Mini (893x533dp full panel) in landscape shrinks to ~893x485dp
/// (aspect ratio 1.84), making it look like a landscape phone unless we
/// classify using the uncropped [displayLogicalSize].
///
/// When [displayLogicalSize] is absent or much larger than [viewportSize]
/// (e.g. desktop web browser mobile emulation or widget tests that only set
/// `tester.view.physicalSize`), this safely falls back to [viewportSize].
Size resolveDeviceClassificationSize({
  required Size viewportSize,
  Size? displayLogicalSize,
}) {
  if (displayLogicalSize == null || displayLogicalSize.isEmpty) {
    return viewportSize;
  }
  if (viewportSize.isEmpty) {
    return displayLogicalSize;
  }

  final viewLong = viewportSize.longestSide;
  final viewShort = viewportSize.shortestSide;
  final dispLong = displayLogicalSize.longestSide;
  final dispShort = displayLogicalSize.shortestSide;

  final fitsInsideDisplay =
      dispLong + 2.0 >= viewLong && dispShort + 2.0 >= viewShort;
  final longDiff = (dispLong - viewLong).abs();
  final shortDiff = (dispShort - viewShort).abs();

  if (fitsInsideDisplay &&
      longDiff <= kMaxSystemBarDeltaDp &&
      shortDiff <= kMaxSystemBarDeltaDp) {
    return displayLogicalSize;
  }
  return viewportSize;
}

/// Returns true when [size] represents a handheld phone viewport (in either
/// portrait or landscape orientation).
bool isPhoneViewport(Size size) {
  final shortest = size.shortestSide;
  if (shortest <= 0) return false;
  return shortest < kPhoneMaxShortestSide &&
      size.longestSide < kPhoneMaxLongestSide &&
      size.longestSide / shortest >= kPhoneMinAspectRatio;
}

/// Returns true when [width] should render the compact mobile-portrait UI.
bool isCompactMobileWidth(double width) => width < kCompactMobileBreakpoint;

/// Convenience wrapper for [isCompactMobileWidth] using [MediaQuery.sizeOf].
bool isCompactMobileContext(BuildContext context) {
  return isCompactMobileWidth(MediaQuery.sizeOf(context).width);
}

/// Returns true when running natively on Windows, macOS, or Linux desktop
/// (never true on Web so browser mobile emulation still exercises phone guards).
bool isDesktopPlatformTarget(TargetPlatform platform, {required bool isWeb}) {
  if (isWeb) return false;
  return platform == TargetPlatform.windows ||
      platform == TargetPlatform.macOS ||
      platform == TargetPlatform.linux;
}

/// Persisted key in `app_settings` for manual display mode override.
const String kDisplayModeSettingKey = 'display_mode';

/// User-selectable display mode override for devices whose screen density or
/// aspect ratio sits near the phone/tablet boundary (e.g. 8"-8.7" tablets).
enum DisplayModeOverride {
  auto('auto', 'Otomatis', 'Otomatis'),
  phone('phone', 'HP (Portrait)', 'HP'),
  tablet('tablet', 'Tablet (Landscape)', 'Tablet');

  const DisplayModeOverride(this.storageValue, this.label, this.shortBadge);

  final String storageValue;
  final String label;
  final String shortBadge;
}

DisplayModeOverride parseDisplayModeOverride(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'phone':
      return DisplayModeOverride.phone;
    case 'tablet':
      return DisplayModeOverride.tablet;
    default:
      return DisplayModeOverride.auto;
  }
}

/// Resolves whether the app should run in phone-portrait mode taking into
/// account desktop target, manual user override, and viewport classification.
bool resolveIsPhoneMode({
  required DisplayModeOverride overrideMode,
  required bool isDesktop,
  required Size classificationSize,
}) {
  if (isDesktop) return false;
  switch (overrideMode) {
    case DisplayModeOverride.phone:
      return true;
    case DisplayModeOverride.tablet:
      return false;
    case DisplayModeOverride.auto:
      return isPhoneViewport(classificationSize);
  }
}
