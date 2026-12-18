import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/order_type_toggle.dart';
import '../db/app_database.dart';
import 'discount_repository.dart';

class SavedOrderLineInput {
  const SavedOrderLineInput({
    required this.itemType,
    required this.refId,
    required this.itemName,
    required this.unitPrice,
    required this.qty,
    this.note = '',
  });

  final String itemType; // 'product' | 'bundle'
  final int refId;
  final String itemName;
  final int unitPrice;
  final int qty;
  final String note;
}

class SavedOrderWithItems {
  const SavedOrderWithItems({
    required this.order,
    required this.items,
  });

  final SavedOrder order;
  final List<SavedOrderItem> items;

  int get totalQty => items.fold<int>(0, (sum, i) => sum + i.qty);

  int get subtotal => items.fold<int>(0, (sum, i) => sum + (i.unitPrice * i.qty));

  int get discountAmount => DiscountCalculator.calculateAmount(
        subtotal: subtotal,
        type: order.discountType,
        value: order.discountValue,
      );

  int get totalAmount => (subtotal - discountAmount).clamp(0, subtotal);

  OrderType get orderTypeEnum =>
      order.orderType == 'online' ? OrderType.online : OrderType.dineIn;
}

class SavedOrderRepository {
  SavedOrderRepository(this._db);

  final AppDatabase _db;

  /// Watches all saved (unpaid) orders, newest updated first.
  Stream<List<SavedOrderWithItems>> watchSavedOrders() {
    final ordersQuery = _db.select(_db.savedOrders)
      ..orderBy([(o) => OrderingTerm.desc(o.updatedAt)]);
    return ordersQuery.watch().asyncMap((orders) async {
      if (orders.isEmpty) return const <SavedOrderWithItems>[];
      final orderIds = orders.map((o) => o.id).toList();
      final allItems = await (_db.select(_db.savedOrderItems)
            ..where((i) => i.savedOrderId.isIn(orderIds))
            ..orderBy([(i) => OrderingTerm.asc(i.id)]))
          .get();
      final byOrder = <int, List<SavedOrderItem>>{};
      for (final item in allItems) {
        byOrder.putIfAbsent(item.savedOrderId, () => []).add(item);
      }
      return orders
          .map(
            (o) => SavedOrderWithItems(
              order: o,
              items: byOrder[o.id] ?? const [],
            ),
          )
          .toList();
    });
  }

  Future<String> _generateDefaultLabel() async {
    final existing = await _db.select(_db.savedOrders).get();
    var maxNum = 0;
    final regex = RegExp(r'^Pesanan #(\d+)$');
    for (final row in existing) {
      final m = regex.firstMatch(row.label.trim());
      if (m != null) {
        final n = int.tryParse(m.group(1) ?? '');
        if (n != null && n > maxNum) maxNum = n;
      }
    }
    return 'Pesanan #${maxNum + 1}';
  }

  /// Saves a new order or updates an existing saved order without deducting stock.
  Future<SavedOrder> saveOrUpdateOrder({
    int? savedOrderId,
    int? tableId,
    String? label,
    required OrderType orderType,
    required String discountType,
    required int discountValue,
    String discountPresetName = '',
    required int userId,
    required String cashierName,
    required List<SavedOrderLineInput> items,
    DateTime? timestamp,
  }) async {
    if (items.isEmpty) {
      throw StateError('Keranjang masih kosong.');
    }
    final now = timestamp ?? DateTime.now();
    final trimmedLabel = (label ?? '').trim();

    return _db.transaction(() async {
      final finalLabel =
          trimmedLabel.isNotEmpty ? trimmedLabel : await _generateDefaultLabel();

      int targetId;
      if (savedOrderId != null) {
        final existing = await (_db.select(_db.savedOrders)
              ..where((o) => o.id.equals(savedOrderId)))
            .getSingleOrNull();
        if (existing != null) {
          await (_db.update(_db.savedOrders)
                ..where((o) => o.id.equals(savedOrderId)))
              .write(
            SavedOrdersCompanion(
              label: Value(trimmedLabel.isNotEmpty ? trimmedLabel : existing.label),
              tableId: Value(tableId ?? existing.tableId),
              orderType: Value(orderType == OrderType.online ? 'online' : 'dine_in'),
              discountType: Value(discountType),
              discountValue: Value(discountValue),
              discountPresetName: Value(discountPresetName),
              userId: Value(userId),
              cashierName: Value(cashierName),
              updatedAt: Value(now),
            ),
          );
          await (_db.delete(_db.savedOrderItems)
                ..where((i) => i.savedOrderId.equals(savedOrderId)))
              .go();
          targetId = savedOrderId;
        } else {
          targetId = await _db.into(_db.savedOrders).insert(
                SavedOrdersCompanion.insert(
                  label: finalLabel,
                  tableId: Value(tableId),
                  orderType: orderType == OrderType.online ? 'online' : 'dine_in',
                  discountType: Value(discountType),
                  discountValue: Value(discountValue),
                  discountPresetName: Value(discountPresetName),
                  userId: userId,
                  cashierName: cashierName,
                  createdAt: now,
                  updatedAt: now,
                ),
              );
        }
      } else {
        targetId = await _db.into(_db.savedOrders).insert(
              SavedOrdersCompanion.insert(
                label: finalLabel,
                tableId: Value(tableId),
                orderType: orderType == OrderType.online ? 'online' : 'dine_in',
                discountType: Value(discountType),
                discountValue: Value(discountValue),
                discountPresetName: Value(discountPresetName),
                userId: userId,
                cashierName: cashierName,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      await _db.batch((batch) {
        batch.insertAll(
          _db.savedOrderItems,
          items
              .map(
                (line) => SavedOrderItemsCompanion.insert(
                  savedOrderId: targetId,
                  itemType: line.itemType,
                  refId: line.refId,
                  itemName: line.itemName,
                  unitPrice: line.unitPrice,
                  qty: line.qty,
                  note: Value(line.note.trim()),
                ),
              )
              .toList(),
        );
      });

      return (_db.select(_db.savedOrders)..where((o) => o.id.equals(targetId)))
          .getSingle();
    });
  }

  Future<void> deleteSavedOrder(int id) async {
    await (_db.delete(_db.savedOrders)..where((o) => o.id.equals(id))).go();
  }
}

final savedOrderRepositoryProvider = Provider<SavedOrderRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SavedOrderRepository(db);
});

final savedOrdersProvider = StreamProvider<List<SavedOrderWithItems>>((ref) {
  return ref.watch(savedOrderRepositoryProvider).watchSavedOrders();
});
