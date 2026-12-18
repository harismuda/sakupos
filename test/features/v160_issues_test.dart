import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/utils/esc_pos_builder.dart';
import 'package:seporsi_mini_pos/core/widgets/order_type_toggle.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/backup_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/pos_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/saved_order_repository.dart';

import '../test_helpers.dart';

void main() {
  test('Issue #34: isBackupReminderDue evaluates backup intervals & snooze accurately', () {
    final now = DateTime(2026, 12, 18, 12, 0);

    // No transactions -> never remind
    expect(isBackupReminderDue(transactionCount: 0, now: now), isFalse);

    // < 20 tx and < 7 days old -> not yet due
    expect(
      isBackupReminderDue(
        transactionCount: 5,
        firstTransactionAt: now.subtract(const Duration(days: 2)),
        now: now,
      ),
      isFalse,
    );

    // >= 20 tx without backup -> due
    expect(
      isBackupReminderDue(transactionCount: 20, now: now),
      isTrue,
    );

    // >= 7 days since first tx without backup -> due
    expect(
      isBackupReminderDue(
        transactionCount: 3,
        firstTransactionAt: now.subtract(const Duration(days: 8)),
        now: now,
      ),
      isTrue,
    );

    // Snoozed into the future -> suppressed
    expect(
      isBackupReminderDue(
        transactionCount: 25,
        snoozedUntil: now.add(const Duration(days: 2)),
        now: now,
      ),
      isFalse,
    );

    // Fresh backup (< 7 days ago) -> suppressed
    expect(
      isBackupReminderDue(
        transactionCount: 50,
        lastBackupAt: now.subtract(const Duration(days: 3)),
        now: now,
      ),
      isFalse,
    );

    // Stale backup (>= 7 days ago) -> due
    expect(
      isBackupReminderDue(
        transactionCount: 50,
        lastBackupAt: now.subtract(const Duration(days: 7)),
        now: now,
      ),
      isTrue,
    );
  });

  test('Issue #33: Item notes persist across SavedOrder, Checkout, and ESC/POS thermal receipt', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await seedTestFixtures(db);

    final savedRepo = SavedOrderRepository(db);
    final posRepo = PosRepository(db);
    final products = await db.select(db.products).get();
    final p = products.first;
    final admin = (await db.select(db.users).get()).first;

    // 1. Save Open Bill with item note
    final saved = await savedRepo.saveOrUpdateOrder(
      label: 'Meja 01',
      orderType: OrderType.dineIn,
      discountType: 'none',
      discountValue: 0,
      userId: admin.id,
      cashierName: admin.name,
      items: [
        SavedOrderLineInput(
          itemType: 'product',
          refId: p.id,
          itemName: p.name,
          unitPrice: p.priceDineIn,
          qty: 1,
          note: 'Less Sugar, No Ice',
        ),
      ],
    );
    final loadedSaved = await savedRepo.watchSavedOrders().first;
    expect(loadedSaved.first.items.first.note, 'Less Sugar, No Ice');

    // 2. Checkout with item note
    final tx = await posRepo.checkout(
      userId: admin.id,
      cashierName: admin.name,
      orderType: OrderType.dineIn,
      paymentMethod: 'cash',
      cashReceived: p.priceDineIn,
      savedOrderId: saved.id,
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: p.id,
          itemName: p.name,
          unitPrice: p.priceDineIn,
          qty: 1,
          note: 'Less Sugar, No Ice',
        ),
      ],
    );
    final txItems = await (db.select(db.transactionItems)
          ..where((i) => i.transactionId.equals(tx.id)))
        .get();
    expect(txItems.first.note, 'Less Sugar, No Ice');

    // 3. ESC/POS thermal receipt includes item note
    final bytes = buildTransactionReceiptBytes(
      brand: const BrandSettings(storeName: 'Kedai Test'),
      transaction: tx,
      items: txItems,
    );
    final decoded = latin1.decode(bytes);
    expect(decoded, contains('Catatan: Less Sugar, No Ice'));
  });
}
