import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/pin_hasher.dart';
import '../../features/auth/auth_controller.dart';
import '../db/app_database.dart';
import 'backup_repository.dart';

const String kSettingOnboardingCompleted = 'onboarding_completed';
const String kSettingSampleDataLoaded = 'sample_data_loaded';
const String kSettingSampleDataIds = 'sample_data_ids';

class OnboardingException implements Exception {
  OnboardingException(this.message);
  final String message;

  @override
  String toString() => message;
}

class OnboardingRepository {
  OnboardingRepository(this._ref);

  final Ref _ref;

  AppDatabase get _db => _ref.read(appDatabaseProvider);

  /// Emits `true` ONLY for freshly-created databases that explicitly have
  /// `onboarding_completed = 'false'`. Pre-existing UMKM databases upgraded
  /// from earlier versions lack this key and bypass onboarding automatically.
  Stream<bool> watchNeedsOnboarding() {
    return _db.select(_db.appSettings).watch().map((rows) {
      for (final row in rows) {
        if (row.key == kSettingOnboardingCompleted) {
          return row.value.trim().toLowerCase() == 'false';
        }
      }
      return false;
    });
  }

  Stream<bool> watchSampleDataLoaded() {
    return _db.select(_db.appSettings).watch().map((rows) {
      for (final row in rows) {
        if (row.key == kSettingSampleDataLoaded) {
          return row.value.trim().toLowerCase() == 'true';
        }
      }
      return false;
    });
  }

  /// Completes initial 30-second store setup atomically:
  /// 1. Saves store name & tagline
  /// 2. Sets the admin's own 6-digit PIN (replaces default `123456`)
  /// 3. Optionally loads UMKM F&B sample catalog with tracked IDs for 1-click removal
  /// 4. Marks `onboarding_completed = 'true'` and returns the active Admin session.
  Future<ActiveSession> completeOnboarding({
    required String storeName,
    required String storeTagline,
    required String adminPin,
    String adminName = 'Admin',
    required bool loadSampleData,
  }) async {
    final cleanStore = storeName.trim();
    if (cleanStore.isEmpty) {
      throw OnboardingException('Nama usaha wajib diisi.');
    }
    final cleanTagline = storeTagline.trim().isEmpty
        ? kDefaultStoreTagline
        : storeTagline.trim();
    final cleanAdminName = adminName.trim().isEmpty ? 'Admin' : adminName.trim();

    if (!PinHasher.isValidPinFormat(adminPin)) {
      throw OnboardingException('PIN Admin harus tepat 6 digit angka.');
    }

    return _db.transaction(() async {
      // 1. Update brand identity
      await _db.into(_db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(key: 'store_name', value: cleanStore),
          );
      await _db.into(_db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'store_tagline',
              value: cleanTagline,
            ),
          );

      // 2. Update existing initial admin user (or create one if missing)
      final salt = PinHasher.generateSalt();
      final hash = PinHasher.hashPin(adminPin, salt);

      final existingAdmins = await (_db.select(_db.users)
            ..where((u) => u.role.equals('admin'))
            ..orderBy([(u) => OrderingTerm.asc(u.id)]))
          .get();

      late final int adminId;
      if (existingAdmins.isNotEmpty) {
        adminId = existingAdmins.first.id;
        await (_db.update(_db.users)..where((u) => u.id.equals(adminId))).write(
          UsersCompanion(
            name: Value(cleanAdminName),
            pinSalt: Value(salt),
            pinHash: Value(hash),
            isActive: const Value(true),
          ),
        );
      } else {
        adminId = await _db.into(_db.users).insert(
              UsersCompanion.insert(
                name: cleanAdminName,
                role: 'admin',
                pinSalt: salt,
                pinHash: hash,
                isActive: const Value(true),
              ),
            );
      }

      // 3. Optionally insert UMKM F&B sample pack
      if (loadSampleData) {
        await _insertSamplePackLocked();
      } else {
        await _db.into(_db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: kSettingSampleDataLoaded,
                value: 'false',
              ),
            );
      }

      // 4. Mark onboarding completed
      await _db.into(_db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: kSettingOnboardingCompleted,
              value: 'true',
            ),
          );

      return ActiveSession(
        userId: adminId,
        name: cleanAdminName,
        role: 'admin',
      );
    });
  }

  Future<void> _insertSamplePackLocked() async {
    final minumanId = await _db.into(_db.categories).insert(
          CategoriesCompanion.insert(
            name: 'Minuman',
            sortOrder: const Value(1),
            isActive: const Value(true),
          ),
        );
    final snackId = await _db.into(_db.categories).insert(
          CategoriesCompanion.insert(
            name: 'Makanan & Snack',
            sortOrder: const Value(2),
            isActive: const Value(true),
          ),
        );

    final kopiSusuId = await _db.into(_db.products).insert(
          ProductsCompanion.insert(
            categoryId: minumanId,
            name: 'Es Kopi Susu Gula Aren',
            description: const Value('Espresso house blend, susu segar & gula aren'),
            priceDineIn: 18000,
            priceOnline: 22000,
            stock: const Value(25),
            isActive: const Value(true),
          ),
        );
    final americanoId = await _db.into(_db.products).insert(
          ProductsCompanion.insert(
            categoryId: minumanId,
            name: 'Iced Americano',
            description: const Value('Double shot arabika segar dengan es'),
            priceDineIn: 15000,
            priceOnline: 19000,
            stock: const Value(20),
            isActive: const Value(true),
          ),
        );
    final tehLeciId = await _db.into(_db.products).insert(
          ProductsCompanion.insert(
            categoryId: minumanId,
            name: 'Es Teh Leci',
            description: const Value('Teh wangi dingin dengan buah leci manis'),
            priceDineIn: 12000,
            priceOnline: 15000,
            stock: const Value(30),
            isActive: const Value(true),
          ),
        );
    final rotiBakarId = await _db.into(_db.products).insert(
          ProductsCompanion.insert(
            categoryId: snackId,
            name: 'Roti Bakar Cokelat Keju',
            description: const Value('Roti panggang renyah isi cokelat & keju parut'),
            priceDineIn: 15000,
            priceOnline: 19000,
            stock: const Value(15),
            isActive: const Value(true),
          ),
        );
    final kentangId = await _db.into(_db.products).insert(
          ProductsCompanion.insert(
            categoryId: snackId,
            name: 'Kentang Goreng Crispy',
            description: const Value('Kentang goreng renyah dengan saus sambal & mayo'),
            priceDineIn: 14000,
            priceOnline: 18000,
            stock: const Value(20),
            isActive: const Value(true),
          ),
        );
    final nasiAyamId = await _db.into(_db.products).insert(
          ProductsCompanion.insert(
            categoryId: snackId,
            name: 'Nasi Ayam Sambal Matah',
            description: const Value('Nasi hangat, ayam crispy & sambal matah segar'),
            priceDineIn: 25000,
            priceOnline: 30000,
            stock: const Value(15),
            isActive: const Value(true),
          ),
        );

    final bundleId = await _db.into(_db.bundles).insert(
          BundlesCompanion.insert(
            name: 'Paket Ngopi Santai',
            priceDineIn: 28000,
            priceOnline: 35000,
            isActive: const Value(true),
          ),
        );
    await _db.into(_db.bundleItems).insert(
          BundleItemsCompanion.insert(
            bundleId: bundleId,
            productId: kopiSusuId,
            qty: const Value(1),
          ),
        );
    await _db.into(_db.bundleItems).insert(
          BundleItemsCompanion.insert(
            bundleId: bundleId,
            productId: rotiBakarId,
            qty: const Value(1),
          ),
        );

    final discountId = await _db.into(_db.discounts).insert(
          DiscountsCompanion.insert(
            name: 'Promo Opening 10%',
            type: 'percent',
            value: 10,
            allowStaff: const Value(true),
            isActive: const Value(true),
          ),
        );

    final idsJson = jsonEncode({
      'categoryIds': [minumanId, snackId],
      'productIds': [
        kopiSusuId,
        americanoId,
        tehLeciId,
        rotiBakarId,
        kentangId,
        nasiAyamId,
      ],
      'bundleIds': [bundleId],
      'discountIds': [discountId],
    });

    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: kSettingSampleDataLoaded,
            value: 'true',
          ),
        );
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: kSettingSampleDataIds,
            value: idsJson,
          ),
        );
  }

  /// Removes only the tracked sample catalog entries created during onboarding.
  /// Preserves any real products/categories added by the merchant and handles
  /// foreign-key constraints gracefully if a sample discount was used in a test sale.
  Future<void> clearSampleData() async {
    await _db.transaction(() async {
      final rawRow = await (_db.select(_db.appSettings)
            ..where((s) => s.key.equals(kSettingSampleDataIds)))
          .getSingleOrNull();

      if (rawRow != null && rawRow.value.trim().isNotEmpty) {
        final decoded = jsonDecode(rawRow.value);
        if (decoded is Map<String, dynamic>) {
          final bundleIds = _toIntList(decoded['bundleIds']);
          final productIds = _toIntList(decoded['productIds']);
          final categoryIds = _toIntList(decoded['categoryIds']);
          final discountIds = _toIntList(decoded['discountIds']);

          // 1. Delete sample bundles first (cascades bundle_items)
          if (bundleIds.isNotEmpty) {
            await (_db.delete(_db.bundles)
                  ..where((b) => b.id.isIn(bundleIds)))
                .go();
          }

          // 2. Delete sample products (unless referenced by a user-created bundle)
          for (final pid in productIds) {
            final usedInBundle = await (_db.select(_db.bundleItems)
                  ..where((bi) => bi.productId.equals(pid)))
                .get();
            if (usedInBundle.isEmpty) {
              await (_db.delete(_db.products)
                    ..where((p) => p.id.equals(pid)))
                  .go();
            } else {
              await (_db.update(_db.products)..where((p) => p.id.equals(pid)))
                  .write(const ProductsCompanion(isActive: Value(false)));
            }
          }

          // 3. Delete sample categories only if no remaining products belong to them
          for (final cid in categoryIds) {
            final remainingProducts = await (_db.select(_db.products)
                  ..where((p) => p.categoryId.equals(cid)))
                .get();
            if (remainingProducts.isEmpty) {
              await (_db.delete(_db.categories)
                    ..where((c) => c.id.equals(cid)))
                  .go();
            }
          }

          // 4. Delete sample discounts (or deactivate if referenced by a transaction)
          for (final did in discountIds) {
            final usedInTx = await (_db.select(_db.transactions)
                  ..where((t) => t.discountId.equals(did)))
                .get();
            if (usedInTx.isEmpty) {
              await (_db.delete(_db.discounts)
                    ..where((d) => d.id.equals(did)))
                  .go();
            } else {
              await (_db.update(_db.discounts)..where((d) => d.id.equals(did)))
                  .write(const DiscountsCompanion(isActive: Value(false)));
            }
          }
        }
      }

      await _db.into(_db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: kSettingSampleDataLoaded,
              value: 'false',
            ),
          );
      await _db.into(_db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: kSettingSampleDataIds,
              value: '',
            ),
          );
    });
  }

  List<int> _toIntList(Object? raw) {
    if (raw is! List) return const [];
    return raw.whereType<num>().map((e) => e.toInt()).toList();
  }
}

final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) {
  return OnboardingRepository(ref);
});

final needsOnboardingProvider = StreamProvider<bool>((ref) {
  return ref.watch(onboardingRepositoryProvider).watchNeedsOnboarding();
});

final sampleDataLoadedProvider = StreamProvider<bool>((ref) {
  return ref.watch(onboardingRepositoryProvider).watchSampleDataLoaded();
});
