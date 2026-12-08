import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../data/repositories/backup_repository.dart';
import 'date_formatter.dart';
import 'issue_reporter.dart';
import 'screen_layout.dart';
import 'update_checker.dart';

const String kSettingInstallId = 'analytics_install_id';
const String kSettingLastPingDate = 'analytics_last_ping_date';
const String kSettingAnalyticsEnabled = 'analytics_enabled';

String get kUsagePingEndpoint =>
    '${kIssueRelayEndpoint.replaceFirst(RegExp(r'/+$'), '')}/ping';

/// Generates a random RFC-4122 UUID v4 using [Random.secure] (zero external deps).
String generateAnonymousInstallId([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10

  String hex(int start, int end) => bytes
      .sublist(start, end)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();

  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

String detectUsagePlatform({
  bool? isWebOverride,
  TargetPlatform? platformOverride,
}) {
  if (isWebOverride ?? kIsWeb) return 'web';
  final p = platformOverride ?? defaultTargetPlatform;
  return switch (p) {
    TargetPlatform.android => 'android',
    TargetPlatform.windows => 'windows',
    TargetPlatform.iOS => 'ios',
    TargetPlatform.macOS => 'macos',
    TargetPlatform.linux => 'linux',
    TargetPlatform.fuchsia => 'unknown',
  };
}

String detectUsageDeviceType(
  Size viewportSize, {
  bool? isWebOverride,
  TargetPlatform? platformOverride,
}) {
  final isWeb = isWebOverride ?? kIsWeb;
  final platform = platformOverride ?? defaultTargetPlatform;
  if (isDesktopPlatformTarget(platform, isWeb: isWeb)) {
    return 'desktop';
  }
  if (viewportSize.width <= 0 || viewportSize.height <= 0) {
    return 'unknown';
  }
  return isPhoneViewport(viewportSize) ? 'phone' : 'tablet';
}

/// Sends at most ONE anonymous active-install ping per local calendar day
/// when the device happens to be online.
///
/// Privacy guarantees:
/// - Never sends store name, revenue, transactions, products, or user data.
/// - Respects user opt-out via `analytics_enabled = 'false'` in Settings.
/// - Silently returns `false` when offline or on any error (100% offline-safe).
Future<bool> sendDailyUsagePingIfNeeded({
  required BackupRepository backupRepo,
  required Size viewportSize,
  http.Client? client,
  DateTime? nowOverride,
  String? appVersionOverride,
  String? endpointOverride,
  bool? isWebOverride,
  TargetPlatform? platformOverride,
}) async {
  final ownClient = client == null;
  final httpClient = client ?? http.Client();
  try {
    final enabledRaw = await backupRepo.getSetting(
      kSettingAnalyticsEnabled,
      fallback: 'true',
    );
    if (enabledRaw.trim().toLowerCase() == 'false') {
      return false;
    }

    final endpoint = (endpointOverride ?? kUsagePingEndpoint).trim();
    if (endpoint.isEmpty) return false;

    final today = toIsoDate(nowOverride ?? DateTime.now());
    final lastPingDate = (await backupRepo.getSetting(
      kSettingLastPingDate,
    )).trim();
    if (lastPingDate == today) {
      return false;
    }

    var installId = (await backupRepo.getSetting(kSettingInstallId)).trim();
    if (installId.isEmpty) {
      installId = generateAnonymousInstallId();
      await backupRepo.setSetting(kSettingInstallId, installId);
    }

    final appVersion = appVersionOverride ?? await getCurrentAppVersion();
    final platform = detectUsagePlatform(
      isWebOverride: isWebOverride,
      platformOverride: platformOverride,
    );
    final deviceType = detectUsageDeviceType(
      viewportSize,
      isWebOverride: isWebOverride,
      platformOverride: platformOverride,
    );

    final resp = await httpClient
        .post(
          Uri.parse(endpoint),
          headers: const {
            'Content-Type': 'application/json',
            'User-Agent': 'SakuPOS-App',
          },
          body: jsonEncode({
            'installId': installId,
            'appVersion': appVersion,
            'platform': platform,
            'deviceType': deviceType,
          }),
        )
        .timeout(const Duration(seconds: 4));

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      await backupRepo.setSetting(kSettingLastPingDate, today);
      return true;
    }
    return false;
  } catch (_) {
    // Offline / timeout / DB disposed during test teardown -> ignore silently.
    return false;
  } finally {
    if (ownClient) {
      httpClient.close();
    }
  }
}
