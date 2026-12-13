import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:seporsi_mini_pos/app.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/onboarding_repository.dart';

class _TestDatabaseController extends DatabaseController {
  _TestDatabaseController(this._db);
  final AppDatabase _db;

  @override
  AppDatabase build() => _db;
}

Future<void> _enterPin(WidgetTester tester, String pin) async {
  for (final digit in pin.split('')) {
    await tester.tap(find.text(digit).last);
    await tester.pump(const Duration(milliseconds: 40));
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Fresh install shows 30s Onboarding Wizard on 360x800 phone, loads sample data, auto-logs into POS, and supports 1-click sample cleanup',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Starts at Onboarding Step 1 (Store Name)
      expect(find.text('Kenalkan Usaha Anda'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('onboarding_store_name_field')),
        'Kedai Kopi Nusantara',
      );
      await tester.enterText(
        find.byKey(const Key('onboarding_tagline_field')),
        'Coffee & Snack',
      );
      await tester.tap(find.byKey(const Key('onboarding_next_btn')));
      await tester.pumpAndSettle();

      // Step 2: Custom 6-digit Admin PIN (replaces default 123456)
      expect(find.text('Buat PIN Admin 6 Digit'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('onboarding_pin_field')),
        '258025',
      );
      await tester.enterText(
        find.byKey(const Key('onboarding_confirm_pin_field')),
        '258025',
      );
      await tester.tap(find.byKey(const Key('onboarding_next_btn')));
      await tester.pumpAndSettle();

      // Step 3: Sample UMKM Data (default selected) -> Finish
      expect(find.text('Pilih Katalog Awal'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_finish_btn')));
      await tester.pumpAndSettle();

      // Auto-logged into Daftar Meja -> tapping Take Away before shift opens prompts Buka Shift modal
      expect(find.text('Daftar Meja'), findsOneWidget);
      await tester.tap(find.byKey(const Key('table_list_take_away_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Daftar Meja'), findsOneWidget);
      await tester.tap(find.text('Buka Shift').last);
      await tester.pumpAndSettle();

      // Now that shift is open, tap Take Away to enter POS catalog
      await tester.tap(find.byKey(const Key('table_list_take_away_btn')));
      await tester.pumpAndSettle();

      // POS displays custom brand name & loaded sample items
      expect(find.text('Kedai Kopi Nusantara'), findsOneWidget);
      expect(find.text('Paket Ngopi Santai'), findsOneWidget);
      expect(find.text('Es Kopi Susu Gula Aren'), findsOneWidget);

      // Go to CMS -> Kategori & Menu -> verify 1-click "Hapus Data Contoh"
      await tester.tap(find.byKey(const Key('mobile_pos_menu_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CMS Admin'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('clear_sample_data_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('clear_sample_data_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Hapus Data Contoh'));
      await tester.pumpAndSettle();

      // Sample items cleared and banner disappears
      expect(find.byKey(const Key('clear_sample_data_btn')), findsNothing);
      expect(find.text('Es Kopi Susu Gula Aren'), findsNothing);

      // Return to POS -> Logout -> Old default PIN 123456 rejected, custom 258025 succeeds
      final scaffoldState = tester.firstState<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kembali ke Kasir'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('mobile_pos_menu_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ganti User'));
      await tester.pumpAndSettle();
      // Let any previous SnackBar finish dismissing before tapping bottom numpad row
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);
      await _enterPin(tester, '123456');
      expect(
        find.text('PIN salah. Periksa kembali 6 digit PIN Anda.'),
        findsOneWidget,
      );

      await _enterPin(tester, '258025');
      expect(find.text('Kedai Kopi Nusantara'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Upgraded pre-existing database without onboarding_completed key bypasses wizard straight to PIN Lock',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      // Trigger initial DB open, then remove `onboarding_completed` to simulate legacy v1.x DB
      await db.select(db.users).get();
      await (db.delete(db.appSettings)
            ..where((s) => s.key.equals(kSettingOnboardingCompleted)))
          .go();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);
      expect(find.text('Kenalkan Usaha Anda'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
  );

  testWidgets(
    'Mobile onboarding preserves store name & step across soft-keyboard resize and orientation guard flicker',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Enter store name on Step 1
      await tester.enterText(
        find.byKey(const Key('onboarding_store_name_field')),
        'Kedai Kopi Nusantara',
      );
      await tester.pump();

      // Simulate mobile browser/OS opening soft keyboard (shrinking height + viewInsets.bottom)
      tester.view.physicalSize = const Size(390, 480);
      tester.view.viewInsets = const FakeViewPadding(bottom: 364);
      await tester.pumpAndSettle();

      // Must NOT flip to Landscape guard or lose entered text
      expect(find.text('Kenalkan Usaha Anda'), findsOneWidget);
      expect(find.text('Kedai Kopi Nusantara'), findsOneWidget);

      // Even a transient orientation guard flicker must NOT reset OnboardingScreen state
      tester.view.viewInsets = FakeViewPadding.zero;
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();

      expect(find.text('Kedai Kopi Nusantara'), findsOneWidget);

      // Tap Lanjut -> cleanly advances to Step 2 (PIN Admin)
      await tester.tap(find.byKey(const Key('onboarding_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Buat PIN Admin 6 Digit'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
