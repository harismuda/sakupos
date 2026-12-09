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
