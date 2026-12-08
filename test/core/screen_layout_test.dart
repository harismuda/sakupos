import 'package:drift/native.dart';
import 'package:flutter/material.dart';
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
}
