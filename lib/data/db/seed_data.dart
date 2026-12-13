import 'package:drift/drift.dart';

import '../../core/utils/pin_hasher.dart';
import 'app_database.dart';

/// Seeds a clean initial database containing ONLY the default Superadmin account
/// and baseline app settings (zero dummy products, categories, bundles, or discounts).
Future<void> seedInitialData(AppDatabase db) async {
  final existingUsers = await db.select(db.users).get();
  if (existingUsers.isNotEmpty) return;

  await db.transaction(() async {
    // 1. Default Superadmin (1 user only)
    final adminSalt = PinHasher.generateSalt();
    await db.into(db.users).insert(
          UsersCompanion.insert(
            name: 'Admin',
            role: 'admin',
            pinSalt: adminSalt,
            pinHash: PinHasher.hashPin('123456', adminSalt),
            isActive: const Value(true),
          ),
        );

    // 2. Default App Settings
    await db.batch((batch) {
      batch.insertAll(
        db.appSettings,
        [
          AppSettingsCompanion.insert(key: 'store_name', value: 'SakuPOS'),
          AppSettingsCompanion.insert(
            key: 'store_tagline',
            value: 'Mini POS & CMS',
          ),
          AppSettingsCompanion.insert(key: 'store_logo_path', value: ''),
          AppSettingsCompanion.insert(key: 'qris_nmid', value: ''),
          AppSettingsCompanion.insert(key: 'qris_image_path', value: ''),
          AppSettingsCompanion.insert(key: 'invoice_prefix', value: 'INV'),
          AppSettingsCompanion.insert(
            key: 'onboarding_completed',
            value: 'false',
          ),
        ],
        mode: InsertMode.insertOrIgnore,
      );
    });
  });

  await seedDefaultDiningTables(db);
}

/// Seeds 6 ready-to-use default tables (Meja 01 - Meja 06) when none exist yet.
Future<void> seedDefaultDiningTables(AppDatabase db) async {
  final existing = await db.select(db.diningTables).get();
  if (existing.isNotEmpty) return;

  final defaults = [
    ('Meja 01', 'Area Depan', 2, 1),
    ('Meja 02', 'Area Tengah', 4, 2),
    ('Meja 03', 'Area Tengah', 4, 3),
    ('Meja 04', 'Dekat Jendela', 2, 4),
    ('Meja 05', 'Area Keluarga', 6, 5),
    ('Meja 06', 'Outdoor', 4, 6),
  ];

  await db.batch((batch) {
    batch.insertAll(
      db.diningTables,
      defaults
          .map(
            (d) => DiningTablesCompanion.insert(
              name: d.$1,
              area: Value(d.$2),
              capacity: Value(d.$3),
              isActive: const Value(true),
              sortOrder: Value(d.$4),
            ),
          )
          .toList(),
    );
  });
}
