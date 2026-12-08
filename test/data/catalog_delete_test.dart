import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/catalog_repository.dart';

void main() {
  test('deleteProduct blocks if linked to a bundle, and succeeds once bundle is deleted', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final repo = CatalogRepository(db);
    final catId = await repo.createCategory('Minuman');
    final kopiId = await repo.createProduct(
      categoryId: catId,
      name: 'Kopi Susu',
      priceDineIn: 18000,
      priceOnline: 22000,
      stock: 10,
    );
    final rotiId = await repo.createProduct(
      categoryId: catId,
      name: 'Roti Bakar',
      priceDineIn: 15000,
      priceOnline: 19000,
      stock: 10,
    );

    final bundleId = await repo.createBundle(
      name: 'Paket Ngopi',
      priceDineIn: 28000,
      priceOnline: 35000,
      components: [
        BundleComponentInput(productId: kopiId, qty: 1),
        BundleComponentInput(productId: rotiId, qty: 1),
      ],
    );

    // 1. Product referenced by a bundle cannot be deleted directly
    await expectLater(
      () => repo.deleteProduct(kopiId),
      throwsA(
        isA<CatalogException>().having(
          (e) => e.message,
          'message',
          contains('Paket Ngopi'),
        ),
      ),
    );

    // 2. Delete bundle -> cascades bundle_items while preserving products
    await repo.deleteBundle(bundleId);
    final remainingBundles = await db.select(db.bundles).get();
    expect(remainingBundles, isEmpty);
    final remainingProductsBefore = await db.select(db.products).get();
    expect(remainingProductsBefore, hasLength(2));

    // 3. Now deleting the product succeeds cleanly
    await repo.deleteProduct(kopiId);
    final remainingProductsAfter = await db.select(db.products).get();
    expect(remainingProductsAfter, hasLength(1));
    expect(remainingProductsAfter.first.id, rotiId);
  });
}
