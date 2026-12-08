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

Future<void> _openCmsDrawerAndGo(WidgetTester tester, String label) async {
  final scaffoldState = tester.firstState<ScaffoldState>(find.byType(Scaffold));
  scaffoldState.openDrawer();
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Mobile portrait (360x800) navigates CMS Drawer across Menu, Bundling, Diskon, Pengeluaran, and User & PIN without overflow',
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

      await _enterPin(tester, '123456');

      // Go to CMS Admin from mobile POS menu
      await tester.tap(find.byKey(const Key('mobile_pos_menu_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CMS Admin'));
      await tester.pumpAndSettle();

      // 1. Kategori & Menu
      expect(find.text('Kategori & Menu'), findsAtLeastNWidgets(1));
      expect(find.text('Kelola Kategori'), findsOneWidget);
      expect(find.text('Choco Muffin'), findsOneWidget);

      // 2. Menu Bundling
      await _openCmsDrawerAndGo(tester, 'Menu Bundling');
      expect(find.text('Menu Bundling'), findsAtLeastNWidgets(1));
      expect(find.text('Paket Hemat Pagi'), findsOneWidget);

      // 3. Diskon
      await _openCmsDrawerAndGo(tester, 'Diskon');
      expect(find.text('Diskon'), findsAtLeastNWidgets(1));
      expect(find.text('Diskon Member'), findsOneWidget);

      // 4. Pengeluaran
      await _openCmsDrawerAndGo(tester, 'Pengeluaran');
      expect(find.text('Pengeluaran'), findsAtLeastNWidgets(1));

      // 5. User & PIN
      await _openCmsDrawerAndGo(tester, 'User & PIN');
      expect(find.text('User & PIN'), findsAtLeastNWidgets(1));
      expect(find.text('Proteksi PIN 6 Digit Persisten'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
