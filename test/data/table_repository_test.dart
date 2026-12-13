import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/widgets/order_type_toggle.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/pos_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/saved_order_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/table_repository.dart';

void main() {
  late AppDatabase db;
  late TableRepository tableRepo;
  late SavedOrderRepository savedRepo;
  late PosRepository posRepo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.select(db.users).get();
    tableRepo = TableRepository(db);
    savedRepo = SavedOrderRepository(db);
    posRepo = PosRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds 6 default tables, supports CRUD, links Open Bill to table, blocks delete while occupied, and frees table on checkout', () async {
    final seeded = await tableRepo.watchTables().first;
    expect(seeded.length, 6);
    expect(seeded.first.name, 'Meja 01');

    // Create & update a custom table
    final vip = await tableRepo.createTable(
      name: 'VIP 01',
      area: 'Lantai 2',
      capacity: 8,
    );
    expect(vip.name, 'VIP 01');
    expect(vip.capacity, 8);

    final updatedVip = await tableRepo.updateTable(
      id: vip.id,
      name: 'VIP 01A',
      area: 'Lantai 2',
      capacity: 10,
      isActive: true,
    );
    expect(updatedVip.name, 'VIP 01A');
    expect(updatedVip.capacity, 10);

    // Insert a product and save an Open Bill linked to VIP table
    final catId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Kopi'),
        );
    final prodId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            categoryId: catId,
            name: 'Latte',
            priceDineIn: 22000,
            priceOnline: 25000,
            stock: const Value(10),
          ),
        );

    final bill = await savedRepo.saveOrUpdateOrder(
      tableId: vip.id,
      label: updatedVip.name,
      orderType: OrderType.dineIn,
      discountType: 'none',
      discountValue: 0,
      userId: 1,
      cashierName: 'Admin',
      items: [
        SavedOrderLineInput(
          itemType: 'product',
          refId: prodId,
          itemName: 'Latte',
          unitPrice: 22000,
          qty: 2,
        ),
      ],
    );
    expect(bill.tableId, vip.id);

    // Deleting occupied table must be blocked
    await expectLater(
      () => tableRepo.deleteTable(vip.id),
      throwsA(isA<TableException>()),
    );

    // Paying the bill removes saved order & frees table for deletion
    await posRepo.checkout(
      userId: 1,
      cashierName: 'Admin',
      orderType: OrderType.dineIn,
      paymentMethod: 'cash',
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: prodId,
          itemName: 'Latte',
          unitPrice: 22000,
          qty: 2,
        ),
      ],
      cashReceived: 50000,
      savedOrderId: bill.id,
    );

    await tableRepo.deleteTable(vip.id);
    final remaining = await tableRepo.watchTables().first;
    expect(remaining.length, 6);
  });
}
