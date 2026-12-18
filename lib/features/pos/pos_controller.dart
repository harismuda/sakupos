import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/order_type_toggle.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/discount_repository.dart';
import '../../data/repositories/pos_repository.dart';
import '../../data/repositories/saved_order_repository.dart';
import '../auth/auth_controller.dart';

const int kCategoryFilterBundling = -1;

class CartComponentUsage {
  const CartComponentUsage({
    required this.productId,
    required this.productName,
    required this.qtyPerUnit,
  });

  final int productId;
  final String productName;
  final int qtyPerUnit;
}

class CartItem {
  const CartItem({
    required this.itemType, // 'product' | 'bundle'
    required this.refId,
    required this.name,
    required this.priceDineIn,
    required this.priceOnline,
    required this.qty,
    required this.components,
    this.note = '',
  });

  final String itemType;
  final int refId;
  final String name;
  final int priceDineIn;
  final int priceOnline;
  final int qty;
  final List<CartComponentUsage> components;
  final String note;

  String get key => '$itemType:$refId';

  int unitPrice(OrderType type) =>
      type == OrderType.online ? priceOnline : priceDineIn;

  int lineTotal(OrderType type) => unitPrice(type) * qty;

  CartItem copyWith({
    String? name,
    int? priceDineIn,
    int? priceOnline,
    int? qty,
    List<CartComponentUsage>? components,
    String? note,
  }) {
    return CartItem(
      itemType: itemType,
      refId: refId,
      name: name ?? this.name,
      priceDineIn: priceDineIn ?? this.priceDineIn,
      priceOnline: priceOnline ?? this.priceOnline,
      qty: qty ?? this.qty,
      components: components ?? this.components,
      note: note ?? this.note,
    );
  }
}

class CartDiscountState {
  const CartDiscountState({
    this.presetId,
    this.presetName,
    this.type = 'none',
    this.value = 0,
    this.isCustom = false,
  });

  static const CartDiscountState none = CartDiscountState();

  final int? presetId;
  final String? presetName;
  final String type; // 'none' | 'percent' | 'fixed'
  final int value;
  final bool isCustom;

  bool get isActive => type != 'none' && value > 0;
}

class PosState {
  const PosState({
    this.orderType = OrderType.dineIn,
    this.searchQuery = '',
    this.selectedCategoryId,
    this.items = const [],
    this.discount = CartDiscountState.none,
    this.isCheckingOut = false,
    this.activeSavedOrderId,
    this.activeSavedOrderLabel,
    this.activeTableId,
    this.activeTableName,
  });

  final OrderType orderType;
  final String searchQuery;

  /// `null` = Semua, `-1` = Bundling, `> 0` = Category ID.
  final int? selectedCategoryId;
  final List<CartItem> items;
  final CartDiscountState discount;
  final bool isCheckingOut;
  final int? activeSavedOrderId;
  final String? activeSavedOrderLabel;
  final int? activeTableId;
  final String? activeTableName;

  bool get isEditingSavedOrder => activeSavedOrderId != null;
  bool get hasActiveTable => activeTableId != null;

  int get totalItemCount => items.fold<int>(0, (sum, i) => sum + i.qty);

  int get subtotal =>
      items.fold<int>(0, (sum, i) => sum + i.lineTotal(orderType));

  String? get discountError {
    if (!discount.isActive && discount.type == 'none') return null;
    if (items.isEmpty) return null;
    return DiscountCalculator.validate(
      subtotal: subtotal,
      type: discount.type,
      value: discount.value,
    );
  }

  int get discountAmount {
    if (items.isEmpty || discountError != null) return 0;
    return DiscountCalculator.calculateAmount(
      subtotal: subtotal,
      type: discount.type,
      value: discount.value,
    );
  }

  int get totalAmount {
    if (items.isEmpty) return 0;
    if (discountError != null) return subtotal;
    return subtotal - discountAmount;
  }

  bool get canCheckout =>
      items.isNotEmpty && discountError == null && !isCheckingOut;

  /// Total stock reserved per `productId` across ALL single products & bundles in cart.
  Map<int, int> get reservedStockByProductId {
    final map = <int, int>{};
    for (final item in items) {
      for (final comp in item.components) {
        map[comp.productId] =
            (map[comp.productId] ?? 0) + (comp.qtyPerUnit * item.qty);
      }
    }
    return map;
  }

  int qtyInCart(String itemType, int refId) {
    final targetKey = '$itemType:$refId';
    for (final item in items) {
      if (item.key == targetKey) return item.qty;
    }
    return 0;
  }

  PosState copyWith({
    OrderType? orderType,
    String? searchQuery,
    int? selectedCategoryId,
    bool clearCategory = false,
    List<CartItem>? items,
    CartDiscountState? discount,
    bool? isCheckingOut,
    int? activeSavedOrderId,
    String? activeSavedOrderLabel,
    bool clearActiveSavedOrder = false,
    int? activeTableId,
    String? activeTableName,
    bool clearActiveTable = false,
  }) {
    return PosState(
      orderType: orderType ?? this.orderType,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCategoryId: clearCategory
          ? null
          : (selectedCategoryId ?? this.selectedCategoryId),
      items: items ?? this.items,
      discount: discount ?? this.discount,
      isCheckingOut: isCheckingOut ?? this.isCheckingOut,
      activeSavedOrderId: clearActiveSavedOrder
          ? null
          : (activeSavedOrderId ?? this.activeSavedOrderId),
      activeSavedOrderLabel: clearActiveSavedOrder
          ? null
          : (activeSavedOrderLabel ?? this.activeSavedOrderLabel),
      activeTableId: clearActiveTable
          ? null
          : (activeTableId ?? this.activeTableId),
      activeTableName: clearActiveTable
          ? null
          : (activeTableName ?? this.activeTableName),
    );
  }
}

class PosController extends Notifier<PosState> {
  @override
  PosState build() => const PosState();

  void setOrderType(OrderType type) {
    if (state.orderType == type) return;
    state = state.copyWith(orderType: type);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void selectCategory(int? categoryId) {
    if (categoryId == null) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(selectedCategoryId: categoryId);
    }
  }

  /// Validates combined stock usage (single + bundle) before adding +1 product.
  String? addProduct(
    ProductWithCategory item,
    Map<int, int> liveStockByProductId,
  ) {
    final product = item.product;
    final liveStock = liveStockByProductId[product.id] ?? product.stock;
    final reserved = state.reservedStockByProductId[product.id] ?? 0;

    if (liveStock <= 0) {
      return '${product.name} sedang habis.';
    }
    if (reserved + 1 > liveStock) {
      return 'Stok ${product.name} tidak mencukupi (tersedia $liveStock, sudah di keranjang $reserved).';
    }

    final key = 'product:${product.id}';
    final updated = [...state.items];
    final idx = updated.indexWhere((e) => e.key == key);
    if (idx >= 0) {
      updated[idx] = updated[idx].copyWith(
        name: product.name,
        priceDineIn: product.priceDineIn,
        priceOnline: product.priceOnline,
        qty: updated[idx].qty + 1,
      );
    } else {
      updated.add(
        CartItem(
          itemType: 'product',
          refId: product.id,
          name: product.name,
          priceDineIn: product.priceDineIn,
          priceOnline: product.priceOnline,
          qty: 1,
          components: [
            CartComponentUsage(
              productId: product.id,
              productName: product.name,
              qtyPerUnit: 1,
            ),
          ],
        ),
      );
    }
    state = state.copyWith(items: updated);
    return null;
  }

  /// Validates combined stock usage across ALL bundle components before adding +1 bundle.
  String? addBundle(
    BundleWithComponents item,
    Map<int, int> liveStockByProductId,
  ) {
    if (item.components.isEmpty || item.effectiveStock <= 0) {
      return '${item.bundle.name} sedang habis.';
    }
    final reserved = state.reservedStockByProductId;
    for (final comp in item.components) {
      final liveStock =
          liveStockByProductId[comp.product.id] ?? comp.product.stock;
      final currentUsed = reserved[comp.product.id] ?? 0;
      final nextUsed = currentUsed + comp.bundleItem.qty;
      if (nextUsed > liveStock) {
        return 'Stok ${comp.product.name} tidak cukup untuk menambah ${item.bundle.name} (tersedia $liveStock, terpakai $currentUsed).';
      }
    }

    final key = 'bundle:${item.bundle.id}';
    final updated = [...state.items];
    final idx = updated.indexWhere((e) => e.key == key);
    final usages = item.components
        .map(
          (c) => CartComponentUsage(
            productId: c.product.id,
            productName: c.product.name,
            qtyPerUnit: c.bundleItem.qty,
          ),
        )
        .toList();

    if (idx >= 0) {
      updated[idx] = updated[idx].copyWith(
        name: item.bundle.name,
        priceDineIn: item.bundle.priceDineIn,
        priceOnline: item.bundle.priceOnline,
        qty: updated[idx].qty + 1,
        components: usages,
      );
    } else {
      updated.add(
        CartItem(
          itemType: 'bundle',
          refId: item.bundle.id,
          name: item.bundle.name,
          priceDineIn: item.bundle.priceDineIn,
          priceOnline: item.bundle.priceOnline,
          qty: 1,
          components: usages,
        ),
      );
    }
    state = state.copyWith(items: updated);
    return null;
  }

  String? incrementItem(String key, Map<int, int> liveStockByProductId) {
    final idx = state.items.indexWhere((e) => e.key == key);
    if (idx < 0) return null;
    final target = state.items[idx];
    final reserved = state.reservedStockByProductId;

    for (final comp in target.components) {
      final liveStock = liveStockByProductId[comp.productId] ?? 0;
      final used = reserved[comp.productId] ?? 0;
      if (used + comp.qtyPerUnit > liveStock) {
        return 'Stok ${comp.productName} maksimal $liveStock (terpakai $used).';
      }
    }

    final updated = [...state.items];
    updated[idx] = target.copyWith(qty: target.qty + 1);
    state = state.copyWith(items: updated);
    return null;
  }

  void decrementItem(String key) {
    final idx = state.items.indexWhere((e) => e.key == key);
    if (idx < 0) return;
    final updated = [...state.items];
    final target = updated[idx];
    if (target.qty <= 1) {
      updated.removeAt(idx);
    } else {
      updated[idx] = target.copyWith(qty: target.qty - 1);
    }
    state = state.copyWith(
      items: updated,
      discount: updated.isEmpty ? CartDiscountState.none : state.discount,
    );
  }

  void removeItem(String key) {
    final updated = state.items.where((e) => e.key != key).toList();
    state = state.copyWith(
      items: updated,
      discount: updated.isEmpty ? CartDiscountState.none : state.discount,
    );
  }

  void updateItemNote(String key, String note) {
    final idx = state.items.indexWhere((e) => e.key == key);
    if (idx < 0) return;
    final clean = note.trim();
    final updated = [...state.items];
    updated[idx] = updated[idx].copyWith(note: clean);
    state = state.copyWith(items: updated);
  }

  void clearCart() {
    state = state.copyWith(
      items: const [],
      discount: CartDiscountState.none,
      clearActiveSavedOrder: true,
      clearActiveTable: true,
    );
  }

  void togglePresetDiscount(Discount preset) {
    if (state.discount.presetId == preset.id) {
      state = state.copyWith(discount: CartDiscountState.none);
      return;
    }
    state = state.copyWith(
      discount: CartDiscountState(
        presetId: preset.id,
        presetName: preset.name,
        type: preset.type,
        value: preset.value,
        isCustom: false,
      ),
    );
  }

  void setCustomDiscount({required String type, required int value}) {
    if (value <= 0) {
      state = state.copyWith(
        discount: CartDiscountState(
          type: type,
          value: 0,
          isCustom: true,
        ),
      );
      return;
    }
    state = state.copyWith(
      discount: CartDiscountState(
        presetId: null,
        presetName: 'Custom',
        type: type,
        value: value,
        isCustom: true,
      ),
    );
  }

  void clearDiscount() {
    state = state.copyWith(discount: CartDiscountState.none);
  }

  Future<Transaction> completeCheckout({
    required ActiveSession session,
    required String paymentMethod,
    required int cashReceived,
  }) async {
    state = state.copyWith(isCheckingOut: true);
    try {
      final repo = ref.read(posRepositoryProvider);
      final lines = state.items
          .map(
            (i) => CheckoutLineInput(
              itemType: i.itemType,
              refId: i.refId,
              itemName: i.name,
              unitPrice: i.unitPrice(state.orderType),
              qty: i.qty,
              note: i.note,
            ),
          )
          .toList();

      final tx = await repo.checkout(
        userId: session.userId,
        cashierName: session.name,
        orderType: state.orderType,
        paymentMethod: paymentMethod,
        items: lines,
        discountId: state.discount.isActive ? state.discount.presetId : null,
        discountType: state.discount.isActive ? state.discount.type : 'none',
        discountValue: state.discount.isActive ? state.discount.value : 0,
        cashReceived: cashReceived,
        savedOrderId: state.activeSavedOrderId,
      );

      state = state.copyWith(
        items: const [],
        discount: CartDiscountState.none,
        isCheckingOut: false,
        clearActiveSavedOrder: true,
        clearActiveTable: true,
      );
      return tx;
    } catch (_) {
      state = state.copyWith(isCheckingOut: false);
      rethrow;
    }
  }

  /// Saves current cart to `saved_orders` (or updates active saved order) without
  /// deducting stock, then clears the active cart.
  Future<SavedOrder> saveCurrentOrder({
    required ActiveSession session,
    String? label,
  }) async {
    final repo = ref.read(savedOrderRepositoryProvider);
    final lines = state.items
        .map(
          (i) => SavedOrderLineInput(
            itemType: i.itemType,
            refId: i.refId,
            itemName: i.name,
            unitPrice: i.unitPrice(state.orderType),
            qty: i.qty,
            note: i.note,
          ),
        )
        .toList();

    final effectiveLabel = (label ?? '').trim().isNotEmpty
        ? label!.trim()
        : (state.activeTableName ?? '');

    final saved = await repo.saveOrUpdateOrder(
      savedOrderId: state.activeSavedOrderId,
      tableId: state.activeTableId,
      label: effectiveLabel,
      orderType: state.orderType,
      discountType: state.discount.isActive ? state.discount.type : 'none',
      discountValue: state.discount.isActive ? state.discount.value : 0,
      discountPresetName: state.discount.presetName ?? '',
      userId: session.userId,
      cashierName: session.name,
      items: lines,
    );

    clearCart();
    return saved;
  }

  /// Loads a previously saved order back into the active cart for editing or checkout.
  void loadSavedOrder(
    SavedOrderWithItems saved, {
    required List<ProductWithCategory> catalogProducts,
    required List<BundleWithComponents> catalogBundles,
  }) {
    final productById = {for (final p in catalogProducts) p.product.id: p.product};
    final bundleById = {for (final b in catalogBundles) b.bundle.id: b};

    final restoredItems = <CartItem>[];
    for (final line in saved.items) {
      if (line.itemType == 'bundle') {
        final b = bundleById[line.refId];
        restoredItems.add(
          CartItem(
            itemType: 'bundle',
            refId: line.refId,
            name: b?.bundle.name ?? line.itemName,
            priceDineIn: b?.bundle.priceDineIn ?? line.unitPrice,
            priceOnline: b?.bundle.priceOnline ?? line.unitPrice,
            qty: line.qty,
            note: line.note,
            components: b != null
                ? b.components
                    .map(
                      (c) => CartComponentUsage(
                        productId: c.product.id,
                        productName: c.product.name,
                        qtyPerUnit: c.bundleItem.qty,
                      ),
                    )
                    .toList()
                : const [],
          ),
        );
      } else {
        final p = productById[line.refId];
        restoredItems.add(
          CartItem(
            itemType: 'product',
            refId: line.refId,
            name: p?.name ?? line.itemName,
            priceDineIn: p?.priceDineIn ?? line.unitPrice,
            priceOnline: p?.priceOnline ?? line.unitPrice,
            qty: line.qty,
            note: line.note,
            components: [
              CartComponentUsage(
                productId: line.refId,
                productName: p?.name ?? line.itemName,
                qtyPerUnit: 1,
              ),
            ],
          ),
        );
      }
    }

    final restoredDiscount = (saved.order.discountType != 'none' &&
            saved.order.discountValue > 0)
        ? CartDiscountState(
            presetName: saved.order.discountPresetName.isNotEmpty
                ? saved.order.discountPresetName
                : null,
            type: saved.order.discountType,
            value: saved.order.discountValue,
            isCustom: saved.order.discountPresetName.isEmpty ||
                saved.order.discountPresetName == 'Custom',
          )
        : CartDiscountState.none;

    state = state.copyWith(
      orderType: saved.orderTypeEnum,
      items: restoredItems,
      discount: restoredDiscount,
      activeSavedOrderId: saved.order.id,
      activeSavedOrderLabel: saved.order.label,
      activeTableId: saved.order.tableId,
      activeTableName: saved.order.tableId != null ? saved.order.label : null,
      clearActiveTable: saved.order.tableId == null,
    );
  }

  /// Prepares POS cart for a selected dining table (Dine In).
  void selectTableForNewOrder(DiningTable table) {
    state = state.copyWith(
      orderType: OrderType.dineIn,
      items: const [],
      discount: CartDiscountState.none,
      clearActiveSavedOrder: true,
      activeTableId: table.id,
      activeTableName: table.name,
    );
  }

  /// Prepares POS cart for a Take Away (no table) or Online order.
  void startOrderWithoutTable({required OrderType orderType}) {
    state = state.copyWith(
      orderType: orderType,
      items: const [],
      discount: CartDiscountState.none,
      clearActiveSavedOrder: true,
      clearActiveTable: true,
    );
  }
}

final posControllerProvider =
    NotifierProvider<PosController, PosState>(PosController.new);

// Reactive catalog & role-aware discount providers
final activeCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchCategories(onlyActive: true);
});

final activeProductsProvider = StreamProvider<List<ProductWithCategory>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchProducts(onlyActive: true);
});

final activeBundlesProvider = StreamProvider<List<BundleWithComponents>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchBundles(onlyActive: true);
});

final roleDiscountsProvider = StreamProvider<List<Discount>>((ref) {
  final role = ref.watch(authControllerProvider).session?.role ?? 'staff';
  return ref.watch(discountRepositoryProvider).watchActiveDiscountsForRole(role);
});
