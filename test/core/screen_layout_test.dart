import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/app.dart';
import 'package:seporsi_mini_pos/core/utils/screen_layout.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';

class _TestDatabaseController extends DatabaseController {
  _TestDatabaseController(this._db);

  final AppDatabase _db;

  @override
  AppDatabase build() => _db;
}

void main() {
  test(
    'compact 16:10 / 5:3 tablets stay tablets even with high display density',
    () {
      // Realme Pad Mini 1340x800px at DPR 2.0 (or enlarged Display Size).
      expect(isPhoneViewport(const Size(670, 400)), isFalse);
      expect(isPhoneViewport(const Size(400, 670)), isFalse);
      // Realme Pad Mini at DPR 1.75.
      expect(isPhoneViewport(const Size(766, 457)), isFalse);
      // 8" 1280x800 tablet at DPR 2.0.
      expect(isPhoneViewport(const Size(640, 400)), isFalse);
      // 4:3 tablet at high density.
      expect(isPhoneViewport(const Size(512, 384)), isFalse);
      // Real phones, including old 16:9 ones, remain phones.
      expect(isPhoneViewport(const Size(360, 640)), isTrue);
      expect(isPhoneViewport(const Size(412, 915)), isTrue);
      expect(isPhoneViewport(const Size(393, 852)), isTrue);
      expect(isPhoneViewport(const Size(852, 393)), isTrue);
    },
  );

  test(
    'resolveDeviceClassificationSize uses full display for system-bar crop and falls back on emulator/test views',
    () {
      // Android 11 nav-bar crop on Realme Pad Mini landscape (1.5x DPR)
      expect(
        resolveDeviceClassificationSize(
          viewportSize: const Size(893.3, 485.3),
          displayLogicalSize: const Size(893.3, 533.3),
        ),
        const Size(893.3, 533.3),
      );
      // Android 11 nav-bar crop on Realme Pad Mini landscape (2.0x DPR)
      expect(
        resolveDeviceClassificationSize(
          viewportSize: const Size(670, 352),
          displayLogicalSize: const Size(670, 400),
        ),
        const Size(670, 400),
      );
      // Web mobile emulation / widget test default display (1920x1080 or 2400x1800)
      expect(
        resolveDeviceClassificationSize(
          viewportSize: const Size(390, 844),
          displayLogicalSize: const Size(1920, 1080),
        ),
        const Size(390, 844),
      );
      // Cold-start Size.zero viewport still uses full display size
      expect(
        resolveDeviceClassificationSize(
          viewportSize: Size.zero,
          displayLogicalSize: const Size(670, 400),
        ),
        const Size(670, 400),
      );
    },
  );

  test(
    'classifies phone, compact tablet, wide-short desktop, and tablet accurately',
    () {
      expect(isPhoneViewport(const Size(390, 844)), isTrue);
      expect(isPhoneViewport(const Size(360, 800)), isTrue);
      expect(isPhoneViewport(const Size(844, 390)), isTrue); // phone landscape
      expect(isPhoneViewport(const Size(893, 533)), isFalse); // Realme Pad Mini
      expect(isPhoneViewport(const Size(768, 1024)), isFalse); // tablet portrait
      expect(isPhoneViewport(const Size(1280, 480)), isFalse); // wide-short desktop
      expect(isCompactMobileWidth(390), isTrue);
      expect(isCompactMobileWidth(599), isTrue);
      expect(isCompactMobileWidth(600), isFalse);
      expect(
        isDesktopPlatformTarget(TargetPlatform.windows, isWeb: false),
        isTrue,
      );
      expect(
        isDesktopPlatformTarget(TargetPlatform.android, isWeb: false),
        isFalse,
      );
      expect(
        isDesktopPlatformTarget(TargetPlatform.windows, isWeb: true),
        isFalse,
      );
    },
  );

  testWidgets(
    'Phone portrait (390x844 & 360x800) renders PIN Lock without landscape guard or overflow',
    (tester) async {
      for (final size in const [Size(390, 844), Size(360, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        await db.select(db.users).get();
        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'onboarding_completed',
                value: 'true',
              ),
            );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider
                  .overrideWith(() => _TestDatabaseController(db)),
            ],
            child: const SeporsiApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);
        expect(find.text('Putar Perangkat ke Mode Landscape'), findsNothing);
        expect(find.text('Putar HP ke Mode Portrait'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Phone landscape (844x390) displays portrait-required guard on mobile',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.select(db.users).get();
      await db.into(db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'onboarding_completed',
              value: 'true',
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Putar HP ke Mode Portrait'), findsOneWidget);
      expect(find.text('Masukkan 6 Digit PIN'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Wide-short desktop/web window (1280x480) does not trigger portrait guard',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.select(db.users).get();
      await db.into(db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'onboarding_completed',
              value: 'true',
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Putar HP ke Mode Portrait'), findsNothing);
      expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Realme Pad Mini in landscape with Android 11 nav-bar crop stays in tablet landscape',
    (tester) async {
      final recordedOrientations = <List<String>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            recordedOrientations.add(
              (call.arguments as List<dynamic>).cast<String>(),
            );
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.display.resetSize();
      });

      // Test both 1.5x DPR (893x485dp window on 893x533dp display) and
      // 2.0x DPR (670x352dp window on 670x400dp display) with 48dp nav-bar crop.
      for (final scenario in const [
        (display: Size(1340, 800), window: Size(1340, 728), dpr: 1.5),
        (display: Size(1340, 800), window: Size(1340, 704), dpr: 2.0),
      ]) {
        recordedOrientations.clear();
        tester.view.display.size = scenario.display;
        tester.view.physicalSize = scenario.window;
        tester.view.devicePixelRatio = scenario.dpr;

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        await db.select(db.users).get();
        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'onboarding_completed',
                value: 'true',
              ),
            );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider
                  .overrideWith(() => _TestDatabaseController(db)),
            ],
            child: const SeporsiApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Putar HP ke Mode Portrait'), findsNothing);
        expect(find.text('Putar Perangkat ke Mode Landscape'), findsNothing);
        expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);
        expect(
          recordedOrientations.last,
          containsAll(const [
            'DeviceOrientation.landscapeLeft',
            'DeviceOrientation.landscapeRight',
          ]),
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await db.close();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Tablet starting in portrait requests landscape orientation immediately even on guard screen',
    (tester) async {
      final recordedOrientations = <List<String>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            recordedOrientations.add(
              (call.arguments as List<dynamic>).cast<String>(),
            );
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.display.resetSize();
      });

      tester.view.display.size = const Size(800, 1340);
      tester.view.physicalSize = const Size(800, 1244);
      tester.view.devicePixelRatio = 2.0;

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.select(db.users).get();
      await db.into(db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'onboarding_completed',
              value: 'true',
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Putar Perangkat ke Mode Landscape'), findsOneWidget);
      expect(recordedOrientations, isNotEmpty);
      expect(
        recordedOrientations.last,
        containsAll(const [
          'DeviceOrientation.landscapeLeft',
          'DeviceOrientation.landscapeRight',
        ]),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  test('DisplayModeOverride parsing and resolveIsPhoneMode work accurately', () {
    expect(parseDisplayModeOverride(null), DisplayModeOverride.auto);
    expect(parseDisplayModeOverride(''), DisplayModeOverride.auto);
    expect(parseDisplayModeOverride('unknown'), DisplayModeOverride.auto);
    expect(parseDisplayModeOverride('phone'), DisplayModeOverride.phone);
    expect(parseDisplayModeOverride('tablet'), DisplayModeOverride.tablet);

    expect(
      resolveIsPhoneMode(
        overrideMode: DisplayModeOverride.tablet,
        isDesktop: false,
        classificationSize: const Size(390, 844),
      ),
      isFalse,
    );
    expect(
      resolveIsPhoneMode(
        overrideMode: DisplayModeOverride.phone,
        isDesktop: false,
        classificationSize: const Size(893, 533),
      ),
      isTrue,
    );
    expect(
      resolveIsPhoneMode(
        overrideMode: DisplayModeOverride.phone,
        isDesktop: true,
        classificationSize: const Size(1280, 800),
      ),
      isFalse,
    );
  });

  testWidgets(
    'Portrait guard escape button switches device to Tablet mode immediately',
    (tester) async {
      final recordedOrientations = <List<String>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            recordedOrientations.add(
              (call.arguments as List<dynamic>).cast<String>(),
            );
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.select(db.users).get();
      await db.into(db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'onboarding_completed',
              value: 'true',
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Putar HP ke Mode Portrait'), findsOneWidget);
      await tester.tap(find.text('Ini Tablet? Gunakan Mode Tablet'));
      await tester.pumpAndSettle();

      expect(find.text('Putar HP ke Mode Portrait'), findsNothing);
      expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);
      expect(
        recordedOrientations.last,
        containsAll(const [
          'DeviceOrientation.landscapeLeft',
          'DeviceOrientation.landscapeRight',
        ]),
      );

      final saved = await (db.select(db.appSettings)
            ..where((t) => t.key.equals('display_mode')))
          .getSingleOrNull();
      expect(saved?.value, 'tablet');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Landscape guard escape button switches device to Phone mode immediately',
    (tester) async {
      final recordedOrientations = <List<String>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            recordedOrientations.add(
              (call.arguments as List<dynamic>).cast<String>(),
            );
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      tester.view.physicalSize = const Size(768, 1024);
      tester.view.devicePixelRatio = 1.0;

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.select(db.users).get();
      await db.into(db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'onboarding_completed',
              value: 'true',
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Putar Perangkat ke Mode Landscape'), findsOneWidget);
      await tester.tap(find.text('Ini HP? Gunakan Mode HP'));
      await tester.pumpAndSettle();

      expect(find.text('Putar Perangkat ke Mode Landscape'), findsNothing);
      expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);
      expect(
        recordedOrientations.last,
        containsAll(const [
          'DeviceOrientation.portraitUp',
          'DeviceOrientation.portraitDown',
        ]),
      );

      final saved = await (db.select(db.appSettings)
            ..where((t) => t.key.equals('display_mode')))
          .getSingleOrNull();
      expect(saved?.value, 'phone');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
