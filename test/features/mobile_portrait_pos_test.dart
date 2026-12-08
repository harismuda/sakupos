import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:seporsi_mini_pos/app.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';

import '../test_helpers.dart';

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

Future<void> _teardown(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  await db.close();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Mobile portrait (390x844) Admin POS renders compact TopBar, 2-col catalog, Cart Sheet, and menu with CMS Admin',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await seedTestFixtures(db);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      await _enterPin(tester, '123456');

      // Compact TopBar menu button exists & Sticky Cart Bar is visible
      expect(find.byKey(const Key('mobile_pos_menu_btn')), findsOneWidget);
      expect(find.text('Lihat Keranjang'), findsOneWidget);
      expect(find.text('Dine In'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);

      // Add item to cart and open Cart Bottom Sheet
      await tester.tap(find.text('Choco Muffin'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 item'), findsWidgets);

      await tester.tap(find.text('Lihat Keranjang'));
      await tester.pumpAndSettle();
      expect(find.text('Keranjang'), findsOneWidget);
      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('QRIS'), findsOneWidget);

      // Close Cart Sheet
      await tester.tapAt(const Offset(195, 30));
      await tester.pumpAndSettle();

      // Open mobile POS menu and verify Admin options
      await tester.tap(find.byKey(const Key('mobile_pos_menu_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Hari Ini'), findsOneWidget);
      expect(find.text('CMS Admin'), findsOneWidget);
      expect(find.text('Ganti User'), findsOneWidget);

      await _teardown(tester, db);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Mobile portrait (360x800) Staff POS hides CMS Admin in mobile menu without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await seedTestFixtures(db);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
          ],
          child: const SeporsiApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Login as Staff (654321)
      await _enterPin(tester, '654321');

      expect(find.byKey(const Key('mobile_pos_menu_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('mobile_pos_menu_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Hari Ini'), findsOneWidget);
      expect(find.text('CMS Admin'), findsNothing);
      expect(find.text('Ganti User'), findsOneWidget);

      await _teardown(tester, db);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
