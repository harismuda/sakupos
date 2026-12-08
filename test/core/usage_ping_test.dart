import 'dart:convert';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seporsi_mini_pos/core/utils/usage_ping.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/backup_repository.dart';

class _TestDbController extends DatabaseController {
  _TestDbController(this._db);
  final AppDatabase _db;

  @override
  AppDatabase build() => _db;
}

void main() {
  test('generateAnonymousInstallId outputs valid UUID v4 strings', () {
    final id1 = generateAnonymousInstallId(Random(1));
    final id2 = generateAnonymousInstallId(Random(2));
    final uuidV4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(uuidV4.hasMatch(id1), isTrue);
    expect(uuidV4.hasMatch(id2), isTrue);
    expect(id1, isNot(equals(id2)));
  });

  test('detectUsageDeviceType distinguishes phone, tablet, and desktop', () {
    expect(
      detectUsageDeviceType(
        const Size(390, 844),
        isWebOverride: false,
        platformOverride: TargetPlatform.android,
      ),
      'phone',
    );
    expect(
      detectUsageDeviceType(
        const Size(893, 533), // Realme Pad Mini
        isWebOverride: false,
        platformOverride: TargetPlatform.android,
      ),
      'tablet',
    );
    expect(
      detectUsageDeviceType(
        const Size(1280, 800),
        isWebOverride: false,
        platformOverride: TargetPlatform.windows,
      ),
      'desktop',
    );
  });

  test('sends anonymous daily ping once per day and reuses installId next day', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith(() => _TestDbController(db))],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final backupRepo = container.read(backupRepositoryProvider);
    final sentPayloads = <Map<String, dynamic>>[];

    final mockClient = MockClient((req) async {
      expect(req.method, 'POST');
      expect(req.url.toString(), 'https://example.workers.dev/ping');
      sentPayloads.add(jsonDecode(req.body) as Map<String, dynamic>);
      return http.Response('{"ok":true,"stored":true}', 200);
    });

    // Day 1 - first call sends ping
    final sentDay1 = await sendDailyUsagePingIfNeeded(
      backupRepo: backupRepo,
      viewportSize: const Size(390, 844),
      client: mockClient,
      nowOverride: DateTime(2026, 12, 8, 9, 0),
      appVersionOverride: '1.2.0',
      endpointOverride: 'https://example.workers.dev/ping',
      isWebOverride: false,
      platformOverride: TargetPlatform.android,
    );
    expect(sentDay1, isTrue);
    expect(sentPayloads, hasLength(1));
    expect(sentPayloads.first.keys, unorderedEquals([
      'installId',
      'appVersion',
      'platform',
      'deviceType',
    ]));
    expect(sentPayloads.first['appVersion'], '1.2.0');
    expect(sentPayloads.first['platform'], 'android');
    expect(sentPayloads.first['deviceType'], 'phone');

    // Day 1 - second call same day is skipped
    final sentDay1Again = await sendDailyUsagePingIfNeeded(
      backupRepo: backupRepo,
      viewportSize: const Size(390, 844),
      client: mockClient,
      nowOverride: DateTime(2026, 12, 8, 18, 30),
      appVersionOverride: '1.2.0',
      endpointOverride: 'https://example.workers.dev/ping',
      isWebOverride: false,
      platformOverride: TargetPlatform.android,
    );
    expect(sentDay1Again, isFalse);
    expect(sentPayloads, hasLength(1));

    // Day 2 - sends again with the exact same persisted installId
    final sentDay2 = await sendDailyUsagePingIfNeeded(
      backupRepo: backupRepo,
      viewportSize: const Size(390, 844),
      client: mockClient,
      nowOverride: DateTime(2026, 12, 9, 8, 0),
      appVersionOverride: '1.2.0',
      endpointOverride: 'https://example.workers.dev/ping',
      isWebOverride: false,
      platformOverride: TargetPlatform.android,
    );
    expect(sentDay2, isTrue);
    expect(sentPayloads, hasLength(2));
    expect(sentPayloads[1]['installId'], sentPayloads[0]['installId']);
  });

  test('offline error fails silently and retries cleanly when back online', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith(() => _TestDbController(db))],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final backupRepo = container.read(backupRepositoryProvider);

    // Offline -> returns false silently and does NOT record last_ping_date
    final offlineClient = MockClient((_) async => throw Exception('No internet'));
    final offlineOk = await sendDailyUsagePingIfNeeded(
      backupRepo: backupRepo,
      viewportSize: const Size(893, 533),
      client: offlineClient,
      nowOverride: DateTime(2026, 12, 8, 10, 0),
      appVersionOverride: '1.2.0',
      endpointOverride: 'https://example.workers.dev/ping',
      isWebOverride: false,
      platformOverride: TargetPlatform.android,
    );
    expect(offlineOk, isFalse);
    expect(await backupRepo.getSetting(kSettingLastPingDate), isEmpty);

    // Back online same day -> retries and succeeds
    var requestsWhenOnline = 0;
    final onlineClient = MockClient((_) async {
      requestsWhenOnline++;
      return http.Response('{"ok":true,"stored":true}', 200);
    });
    final onlineResult = await sendDailyUsagePingIfNeeded(
      backupRepo: backupRepo,
      viewportSize: const Size(893, 533),
      client: onlineClient,
      nowOverride: DateTime(2026, 12, 8, 11, 0),
      appVersionOverride: '1.2.0',
      endpointOverride: 'https://example.workers.dev/ping',
      isWebOverride: false,
      platformOverride: TargetPlatform.android,
    );
    expect(onlineResult, isTrue);
    expect(requestsWhenOnline, 1);
    expect(await backupRepo.getSetting(kSettingLastPingDate), '2026-12-08');
  });
}
