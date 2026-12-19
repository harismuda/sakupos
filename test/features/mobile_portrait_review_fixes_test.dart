import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:seporsi_mini_pos/app.dart';
import 'package:seporsi_mini_pos/core/widgets/confirm_dialog.dart';
import 'package:seporsi_mini_pos/core/widgets/issue_report_modal.dart';
import 'package:seporsi_mini_pos/core/widgets/order_type_toggle.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/features/pos/widgets/product_card.dart';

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
  final takeAway = find.byKey(const Key('table_list_take_away_btn'));
  if (takeAway.evaluate().isNotEmpty) {
    if (find.text('Buka Shift').evaluate().isNotEmpty) {
      await tester.tap(find.text('Buka Shift').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buka Shift').last);
      await tester.pumpAndSettle();
    }
    await tester.tap(takeAway);
    await tester.pumpAndSettle();
  }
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
    'Critical #1: Mobile Cart Sheet checkout -> tapping Lihat Bill on SnackBar opens Preview Bill cleanly',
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

      // Ensure Shift is open
      if (find.text('Buka Shift').evaluate().isNotEmpty) {
        await tester.tap(find.text('Buka Shift').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Buka Shift').last);
        await tester.pumpAndSettle();
      }

      // Add item -> Cart Bottom Sheet -> Cash -> Uang Pas -> Konfirmasi
      await tester.tap(find.text('Choco Muffin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat Keranjang'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cash'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Uang Pas'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Konfirmasi & Selesai'));
      await tester.tap(find.text('Konfirmasi & Selesai'));
      await tester.pumpAndSettle();

      // Tap "Lihat Bill" on the success SnackBar AFTER Cart Bottom Sheet popped!
      expect(find.text('Lihat Bill'), findsOneWidget);
      await tester.tap(find.text('Lihat Bill'));
      await tester.pumpAndSettle();

      expect(find.text('Preview Bill'), findsOneWidget);
      expect(find.text('Simpan / Bagikan PNG'), findsOneWidget);

      // Close Preview Bill -> open Riwayat -> open detail -> open Void Nota dialog at 360x800
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mobile_pos_menu_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Riwayat Hari Ini'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Kasir:').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Void Nota'));
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Void Nota'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Important #1: Secondary CMS & shared dialogs render without overflow at 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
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

      // Go to CMS -> Kategori & Menu -> open Kelola Kategori
      await tester.tap(find.byKey(const Key('mobile_pos_menu_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CMS Admin'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kelola Kategori'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();

      // Open ProductFormDrawer with active soft keyboard (viewInsets.bottom > 0)
      await tester.tap(find.text('Tambah Menu'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      expect(find.text('Tambah Menu Baru'), findsOneWidget);
      tester.view.resetViewInsets();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // Bundling -> open Tambah Paket dialog
      await _openCmsDrawerAndGo(tester, 'Menu Bundling');
      await tester.tap(find.text('Tambah Paket'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // Diskon -> open Tambah Diskon dialog
      await _openCmsDrawerAndGo(tester, 'Diskon');
      await tester.tap(find.text('Tambah Diskon'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // Pengeluaran -> open Catat Pengeluaran dialog
      await _openCmsDrawerAndGo(tester, 'Pengeluaran');
      await tester.tap(find.text('Catat Pengeluaran'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // User & PIN -> open Tambah User dialog
      await _openCmsDrawerAndGo(tester, 'User & PIN');
      await tester.tap(find.text('Tambah User'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // Pengaturan -> open Atur Brand, Atur QRIS, and Laporkan Bug dialogs
      await _openCmsDrawerAndGo(tester, 'Pengaturan');
      await tester.tap(find.text('Atur Brand'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Atur QRIS'));
      await tester.tap(find.text('Atur QRIS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Atur Bahasa'));
      await tester.tap(find.text('Atur Bahasa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Important #1b & #4: Shared ConfirmDialog, IssueReportModal, and compact ProductCard fit 360dp cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late BuildContext rootCtx;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) {
                rootCtx = ctx;
                return SizedBox(
                  width: 162,
                  height: 168,
                  child: ProductCard(
                    name: 'Paket Kopi Sore',
                    subtitle: 'Croissant + Kopi Susu',
                    categoryLabel: 'Bundling',
                    price: 25000,
                    stock: 10,
                    orderType: OrderType.dineIn,
                    inCartQty: 1,
                    isBundle: true,
                    compact: true,
                    savingsAmount: 9000,
                    onTap: () {},
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify compact ProductCard wraps price inside FittedBox to prevent ellipsis
      expect(
        find.ancestor(
          of: find.text('Rp 25.000'),
          matching: find.byType(FittedBox),
        ),
        findsOneWidget,
      );

      // ConfirmDialog with long confirmLabel ('Ya, Restore Sekarang')
      showConfirmDialog(
        rootCtx,
        title: 'Restore Database?',
        message: 'Data saat ini akan diganti.',
        confirmLabel: 'Ya, Restore Sekarang',
        destructive: true,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // IssueReportModal at 360dp
      showIssueReportModal(rootCtx, appVersion: '1.1.0');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Navbar Support button opens donation modal cleanly on tablet landscape & phone portrait',
    (tester) async {
      // 1) Tablet landscape (1280x800)
      tester.view.physicalSize = const Size(1280, 800);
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
      expect(tester.takeException(), isNull);

      expect(find.text('Support'), findsOneWidget);
      await tester.tap(find.text('Support'));
      await tester.pumpAndSettle();
      expect(find.text('Dukung Pengembangan'), findsOneWidget);
      expect(find.text('Dukung via SociaBuzz'), findsOneWidget);
      expect(find.text('Dukung via Saweria'), findsNothing);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 2) Realme Pad Mini (893x533dp -> 1180dp scaled virtual canvas)
      tester.view.physicalSize = const Size(893, 533);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Support'), findsOneWidget);

      // 3) Phone portrait (360x800) via overflow menu
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('mobile_pos_menu_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Support'));
      await tester.pumpAndSettle();
      expect(find.text('Dukung Pengembangan'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
