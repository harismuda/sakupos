import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/widgets/order_type_toggle.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/pos_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/saved_order_repository.dart';

void main() {
  late AppDatabase db;
  late SavedOrderRepository savedRepo;
  late PosRepository posRepo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.select(db.users).get();
    savedRepo = SavedOrderRepository(db);
    posRepo = PosRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('saveOrUpdateOrder creates auto-labeled order without deducting stock, then checkout deducts stock and removes saved order', () async {
    final catId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Kopi'),
        );
    final prodId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            categoryId: catId,
            name: 'Americano',
            priceDineIn: 15000,
            priceOnline: 18000,
            stock: const Value(20),
          ),
        );
    final product = await (db.select(db.products)
          ..where((p) => p.id.equals(prodId)))
        .getSingle();
    final initialStock = product.stock;

    // 1. Save with blank label -> auto-labeled "Pesanan #1"
    final saved1 = await savedRepo.saveOrUpdateOrder(
      label: '',
      orderType: OrderType.dineIn,
      discountType: 'none',
      discountValue: 0,
      userId: 1,
      cashierName: 'Admin',
      items: [
        SavedOrderLineInput(
          itemType: 'product',
          refId: product.id,
          itemName: product.name,
          unitPrice: product.priceDineIn,
          qty: 2,
        ),
      ],
    );
    expect(saved1.label, 'Pesanan #1');

    // Stock MUST remain unchanged after saving
    final afterSaveProduct = await (db.select(db.products)
          ..where((p) => p.id.equals(product.id)))
        .getSingle();
    expect(afterSaveProduct.stock, initialStock);

    // 2. Update label & qty on existing saved order
    final updated = await savedRepo.saveOrUpdateOrder(
      savedOrderId: saved1.id,
      label: 'Meja 3',
      orderType: OrderType.dineIn,
      discountType: 'none',
      discountValue: 0,
      userId: 1,
      cashierName: 'Admin',
      items: [
        SavedOrderLineInput(
          itemType: 'product',
          refId: product.id,
          itemName: product.name,
          unitPrice: product.priceDineIn,
          qty: 3,
        ),
      ],
    );
    expect(updated.id, saved1.id);
    expect(updated.label, 'Meja 3');

    final listed = await savedRepo.watchSavedOrders().first;
    expect(listed.length, 1);
    expect(listed.first.totalQty, 3);

    // 3. Checkout with savedOrderId -> deducts stock & deletes saved order atomically
    await posRepo.checkout(
      userId: 1,
      cashierName: 'Admin',
      orderType: OrderType.dineIn,
      paymentMethod: 'cash',
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: product.id,
          itemName: product.name,
          unitPrice: product.priceDineIn,
          qty: 3,
        ),
      ],
      cashReceived: product.priceDineIn * 3,
      savedOrderId: saved1.id,
    );

    final afterPayProduct = await (db.select(db.products)
          ..where((p) => p.id.equals(product.id)))
        .getSingle();
    expect(afterPayProduct.stock, initialStock - 3);

    final remaining = await savedRepo.watchSavedOrders().first;
    expect(remaining, isEmpty);
  });
}
