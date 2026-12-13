import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import 'saved_order_repository.dart';

class TableException implements Exception {
  const TableException(this.message);
  final String message;

  @override
  String toString() => message;
}

class DiningTableWithBill {
  const DiningTableWithBill({
    required this.table,
    this.activeBill,
  });

  final DiningTable table;
  final SavedOrderWithItems? activeBill;

  bool get isOccupied => activeBill != null;

  /// Short 2-char badge derived from table name (e.g. "Meja 01" -> "01", "VIP 1" -> "V1").
  String get badgeCode {
    final digits = RegExp(r'\d+').firstMatch(table.name)?.group(0);
    if (digits != null && digits.isNotEmpty) {
      return digits.length == 1 ? '0$digits' : digits.substring(0, digits.length > 3 ? 3 : digits.length);
    }
    final clean = table.name.trim().toUpperCase();
    if (clean.isEmpty) return '--';
    return clean.length >= 2 ? clean.substring(0, 2) : clean;
  }
}

class TableRepository {
  TableRepository(this._db);

  final AppDatabase _db;

  Stream<List<DiningTable>> watchTables({bool onlyActive = false}) {
    final query = _db.select(_db.diningTables)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.id),
      ]);
    if (onlyActive) {
      query.where((t) => t.isActive.equals(true));
    }
    return query.watch();
  }

  Future<DiningTable> createTable({
    required String name,
    required String area,
    required int capacity,
    bool isActive = true,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const TableException('Nomor / nama meja wajib diisi.');
    }
    final cleanArea = area.trim().isEmpty ? 'Area Depan' : area.trim();
    final safeCap = capacity.clamp(1, 50);

    final existing = await _db.select(_db.diningTables).get();
    final maxSort = existing.fold<int>(
      0,
      (m, t) => t.sortOrder > m ? t.sortOrder : m,
    );

    final id = await _db.into(_db.diningTables).insert(
          DiningTablesCompanion.insert(
            name: cleanName,
            area: Value(cleanArea),
            capacity: Value(safeCap),
            isActive: Value(isActive),
            sortOrder: Value(maxSort + 1),
          ),
        );
    return (_db.select(_db.diningTables)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<DiningTable> updateTable({
    required int id,
    required String name,
    required String area,
    required int capacity,
    required bool isActive,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const TableException('Nomor / nama meja wajib diisi.');
    }
    final cleanArea = area.trim().isEmpty ? 'Area Depan' : area.trim();
    final safeCap = capacity.clamp(1, 50);

    await (_db.update(_db.diningTables)..where((t) => t.id.equals(id))).write(
      DiningTablesCompanion(
        name: Value(cleanName),
        area: Value(cleanArea),
        capacity: Value(safeCap),
        isActive: Value(isActive),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return (_db.select(_db.diningTables)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> deleteTable(int id) async {
    final activeBill = await (_db.select(_db.savedOrders)
          ..where((o) => o.tableId.equals(id)))
        .getSingleOrNull();
    if (activeBill != null) {
      throw TableException(
        'Meja ini masih memiliki Open Bill aktif ("${activeBill.label}"). Selesaikan atau hapus bill terlebih dahulu.',
      );
    }
    await (_db.delete(_db.diningTables)..where((t) => t.id.equals(id))).go();
  }
}

final tableRepositoryProvider = Provider<TableRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return TableRepository(db);
});

final allTablesProvider = StreamProvider<List<DiningTable>>((ref) {
  return ref.watch(tableRepositoryProvider).watchTables(onlyActive: false);
});

final activeTablesProvider = StreamProvider<List<DiningTable>>((ref) {
  return ref.watch(tableRepositoryProvider).watchTables(onlyActive: true);
});

/// Combines active dining tables with any active saved order (Open Bill) linked to each table.
final tablesWithBillsProvider = Provider<List<DiningTableWithBill>>((ref) {
  final tables = ref.watch(activeTablesProvider).value ?? const <DiningTable>[];
  final bills =
      ref.watch(savedOrdersProvider).value ?? const <SavedOrderWithItems>[];
  final billByTableId = <int, SavedOrderWithItems>{};
  for (final b in bills) {
    final tid = b.order.tableId;
    if (tid != null && !billByTableId.containsKey(tid)) {
      billByTableId[tid] = b;
    }
  }
  return tables
      .map(
        (t) => DiningTableWithBill(
          table: t,
          activeBill: billByTableId[t.id],
        ),
      )
      .toList();
});
