import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/order_type_toggle.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../../data/repositories/saved_order_repository.dart';
import '../../../data/repositories/shift_repository.dart';
import '../../auth/auth_controller.dart';
import '../pos_controller.dart';
import 'saved_orders_modal.dart';
import 'shift_modals.dart';

class CartPanel extends ConsumerStatefulWidget {
  const CartPanel({
    super.key,
    required this.onPayCash,
    required this.onPayQris,
    this.onSaved,
    this.isBottomSheet = false,
  });

  final VoidCallback onPayCash;
  final VoidCallback onPayQris;
  final VoidCallback? onSaved;
  final bool isBottomSheet;

  @override
  ConsumerState<CartPanel> createState() => _CartPanelState();
}

class _CartPanelState extends ConsumerState<CartPanel> {
  bool _showCustomDiscount = false;
  String _customType = 'fixed'; // 'fixed' | 'percent'
  final TextEditingController _customValueController = TextEditingController();

  @override
  void dispose() {
    _customValueController.dispose();
    super.dispose();
  }

  void _showStockWarning(String message) {
    showAppToast(
      context,
      message: message,
      tone: AppToastTone.warning,
      duration: const Duration(seconds: 3),
    );
  }

  Future<void> _handleSaveOrder() async {
    final activeShift = ref.read(activeShiftProvider).value;
    if (activeShift == null) {
      showAppToast(
        context,
        message: 'Buka shift terlebih dahulu sebelum membuat pesanan.',
        tone: AppToastTone.warning,
      );
      showOpenShiftModal(context);
      return;
    }
    final posState = ref.read(posControllerProvider);
    final session = ref.read(authControllerProvider).session;
    if (posState.items.isEmpty || session == null) return;

    final label = await showSaveOrderLabelDialog(
      context,
      initialLabel: posState.activeSavedOrderLabel ??
          posState.activeTableName ??
          '',
      isUpdating: posState.isEditingSavedOrder,
    );
    if (label == null || !mounted) return;

    try {
      final saved = await ref.read(posControllerProvider.notifier).saveCurrentOrder(
            session: session,
            label: label,
          );
      if (!mounted) return;
      _customValueController.clear();
      setState(() => _showCustomDiscount = false);
      widget.onSaved?.call();
      showAppToast(
        context,
        message: 'Pesanan "${saved.label}" disimpan.',
        tone: AppToastTone.success,
      );
    } catch (e) {
      if (!mounted) return;
      showAppToast(
        context,
        message: 'Gagal menyimpan pesanan: $e',
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _confirmClearCart() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Kosongkan Keranjang?',
      message: 'Seluruh item dan diskon pada transaksi ini akan dihapus.',
      confirmLabel: 'Kosongkan',
      destructive: true,
    );
    if (!ok) return;
    _customValueController.clear();
    setState(() => _showCustomDiscount = false);
    ref.read(posControllerProvider.notifier).clearCart();
  }

  void _applyCustomInput(String raw) {
    final parsed = parseRupiahInput(raw);
    ref.read(posControllerProvider.notifier).setCustomDiscount(
          type: _customType,
          value: parsed,
        );
  }

  @override
  Widget build(BuildContext context) {
    final posState = ref.watch(posControllerProvider);
    final session = ref.watch(authControllerProvider).session;
    final isAdmin = session?.isAdmin ?? false;
    final discounts = ref.watch(roleDiscountsProvider).value ?? const [];
    final products =
        ref.watch(activeProductsProvider).value ?? const <ProductWithCategory>[];
    final bundles =
        ref.watch(activeBundlesProvider).value ?? const <BundleWithComponents>[];
    final savedOrders =
        ref.watch(savedOrdersProvider).value ?? const <SavedOrderWithItems>[];
    final liveStockMap = {
      for (final p in products) p.product.id: p.product.stock,
    };

    // Reset local custom field when cart gets cleared after checkout
    if (posState.items.isEmpty && _customValueController.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _customValueController.clear();
          setState(() => _showCustomDiscount = false);
        }
      });
    }

    final discountErr = posState.discountError;

    return Container(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cart Header (synced with Penpot 02)
          Container(
            padding: EdgeInsets.fromLTRB(
              widget.isBottomSheet ? 16 : 20,
              14,
              widget.isBottomSheet ? 10 : 18,
              12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Pesanan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.h2.copyWith(
                            fontSize: widget.isBottomSheet ? 16 : 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: posState.hasActiveTable
                            ? 'Pesanan Dine In untuk ${posState.activeTableName}'
                            : 'Ketuk untuk ganti Dine In / Online',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: posState.hasActiveTable
                              ? null
                              : () {
                                  final next =
                                      posState.orderType == OrderType.dineIn
                                          ? OrderType.online
                                          : OrderType.dineIn;
                                  ref
                                      .read(posControllerProvider.notifier)
                                      .setOrderType(next);
                                },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: posState.orderType == OrderType.online
                                  ? AppColors.onlineSoft
                                  : AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: posState.orderType == OrderType.online
                                    ? AppColors.online.withValues(alpha: 0.3)
                                    : AppColors.border,
                              ),
                            ),
                            child: Text(
                              posState.hasActiveTable
                                  ? 'Dine In · ${posState.activeTableName}'
                                  : posState.isEditingSavedOrder &&
                                          posState.activeSavedOrderLabel != null
                                      ? '${posState.orderType.label} · ${posState.activeSavedOrderLabel}'
                                      : posState.orderType.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.captionMedium.copyWith(
                                fontSize: 11,
                                color: posState.orderType == OrderType.online
                                    ? AppColors.online
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (posState.items.isNotEmpty)
                  TextButton(
                    onPressed: _confirmClearCart,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Kosongkan',
                      style: AppTextStyles.captionMedium.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                        fontSize: widget.isBottomSheet ? 11.5 : 12.5,
                      ),
                    ),
                  ),
                if (widget.isBottomSheet)
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    icon: const FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 15,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
              ],
            ),
          ),

          // Cart Items List
          Expanded(
            child: posState.items.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (savedOrders.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.brandAccentSoft,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.brandAccent
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      const FaIcon(
                                        FontAwesomeIcons.bookmark,
                                        size: 14,
                                        color: AppColors.brandAccent,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Pesanan Tersimpan (${savedOrders.length})',
                                          style: AppTextStyles.bodySemiBold
                                              .copyWith(
                                            color: AppColors.brandAccent,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            showSavedOrdersModal(context),
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text('Lihat Semua'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  ...savedOrders.take(3).map((saved) {
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () {
                                          ref
                                              .read(posControllerProvider
                                                  .notifier)
                                              .loadSavedOrder(
                                                saved,
                                                catalogProducts: products,
                                                catalogBundles: bundles,
                                              );
                                          showAppToast(
                                            context,
                                            message:
                                                'Pesanan "${saved.order.label}" dimuat ke keranjang.',
                                            tone: AppToastTone.success,
                                          );
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: AppColors.border,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      saved.order.label,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: AppTextStyles
                                                          .bodySemiBold,
                                                    ),
                                                    Text(
                                                      '${saved.totalQty} item • ${saved.order.orderType == 'online' ? 'Online' : 'Dine In'}',
                                                      style:
                                                          AppTextStyles.caption,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                formatRupiah(saved.totalAmount),
                                                style: AppTextStyles
                                                    .bodySemiBold
                                                    .copyWith(
                                                  color: AppColors.brandPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          Center(
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: const FaIcon(
                                FontAwesomeIcons.receipt,
                                size: 22,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Keranjang masih kosong',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.h3.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ketuk menu atau paket bundling untuk mulai transaksi.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemCount: posState.items.length,
                    separatorBuilder: (_, _) => const Divider(height: 16),
                    itemBuilder: (context, index) {
                      final item = posState.items[index];
                      final unitPrice = item.unitPrice(posState.orderType);
                      final lineTotal = item.lineTotal(posState.orderType);

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySemiBold.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  formatRupiah(unitPrice),
                                  style: AppTextStyles.numericCaption.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Stepper (- qty +) matching Penpot 02
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _QtyIconButton(
                                icon: FontAwesomeIcons.minus,
                                onTap: () => ref
                                    .read(posControllerProvider.notifier)
                                    .decrementItem(item.key),
                              ),
                              SizedBox(
                                width: 26,
                                child: Text(
                                  '${item.qty}',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.numericBody.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              _QtyIconButton(
                                icon: FontAwesomeIcons.plus,
                                onTap: () {
                                  final err = ref
                                      .read(posControllerProvider.notifier)
                                      .incrementItem(item.key, liveStockMap);
                                  if (err != null) _showStockWarning(err);
                                },
                              ),
                            ],
                          ),

                          const SizedBox(width: 10),

                          // Line total
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 72),
                            child: Text(
                              formatRupiah(lineTotal),
                              textAlign: TextAlign.right,
                              style: AppTextStyles.priceSmall.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => ref
                                .read(posControllerProvider.notifier)
                                .removeItem(item.key),
                            child: const Padding(
                              padding: EdgeInsets.all(5),
                              child: FaIcon(
                                FontAwesomeIcons.trash,
                                size: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),

          // Discount & Totals Footer (synced with Penpot 02)
          Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Discount Section
                Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.tag,
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text('Diskon', style: AppTextStyles.captionMedium),
                    const Spacer(),
                    if (discountErr != null)
                      StatusPill(
                        label: discountErr,
                        tone: StatusTone.danger,
                      )
                    else if (posState.discount.isActive)
                      GestureDetector(
                        onTap: () {
                          _customValueController.clear();
                          setState(() => _showCustomDiscount = false);
                          ref
                              .read(posControllerProvider.notifier)
                              .clearDiscount();
                        },
                        child: Text(
                          'Hapus Diskon',
                          style: AppTextStyles.captionMedium.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                // Preset discount chips + Admin Custom toggle
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final d in discounts) ...[
                        _DiscountChip(
                          label: d.type == 'percent'
                              ? '${d.name} (${d.value}%)'
                              : '${d.name} (${formatRupiah(d.value)})',
                          selected: posState.discount.presetId == d.id,
                          onTap: posState.items.isEmpty
                              ? null
                              : () {
                                  setState(() => _showCustomDiscount = false);
                                  _customValueController.clear();
                                  ref
                                      .read(posControllerProvider.notifier)
                                      .togglePresetDiscount(d);
                                },
                        ),
                        const SizedBox(width: 6),
                      ],
                      // Admin-only custom discount chip
                      if (isAdmin)
                        _DiscountChip(
                          label: 'Custom',
                          icon: FontAwesomeIcons.pen,
                          selected:
                              _showCustomDiscount || posState.discount.isCustom,
                          onTap: posState.items.isEmpty
                              ? null
                              : () {
                                  setState(() {
                                    _showCustomDiscount = !_showCustomDiscount;
                                  });
                                  if (!_showCustomDiscount) {
                                    _customValueController.clear();
                                    ref
                                        .read(posControllerProvider.notifier)
                                        .clearDiscount();
                                  } else {
                                    ref
                                        .read(posControllerProvider.notifier)
                                        .setCustomDiscount(
                                          type: _customType,
                                          value: parseRupiahInput(
                                            _customValueController.text,
                                          ),
                                        );
                                  }
                                },
                        ),
                    ],
                  ),
                ),

                // Admin Custom Discount Input (Rp | %)
                if (isAdmin && _showCustomDiscount && posState.items.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        height: 44,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ModeSwitchChip(
                              label: 'Rp',
                              selected: _customType == 'fixed',
                              onTap: () {
                                setState(() => _customType = 'fixed');
                                _applyCustomInput(_customValueController.text);
                              },
                            ),
                            _ModeSwitchChip(
                              label: '%',
                              selected: _customType == 'percent',
                              onTap: () {
                                setState(() => _customType = 'percent');
                                _applyCustomInput(_customValueController.text);
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: TextField(
                            controller: _customValueController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: _applyCustomInput,
                            style: AppTextStyles.numericBody.copyWith(
                              color: discountErr != null
                                  ? AppColors.danger
                                  : AppColors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: _customType == 'percent'
                                  ? '0 - 100'
                                  : 'Nominal Rp',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              fillColor: discountErr != null
                                  ? AppColors.dangerSoft
                                  : AppColors.surface,
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: discountErr != null
                                      ? AppColors.danger
                                      : AppColors.borderStrong,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: discountErr != null
                                      ? AppColors.danger
                                      : AppColors.brandPrimary,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 12),

                // Subtotal & Discount Rows
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Subtotal', style: AppTextStyles.caption),
                    Text(
                      formatRupiah(posState.subtotal),
                      style: AppTextStyles.numericBody,
                    ),
                  ],
                ),
                if (posState.discountAmount > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Diskon${posState.discount.presetName != null ? ' (${posState.discount.presetName})' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.success,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '-${formatRupiah(posState.discountAmount)}',
                        style: AppTextStyles.numericBody.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Bayar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h3,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          formatRupiah(posState.totalAmount),
                          style: AppTextStyles.priceLarge,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Save Order (Open Bill) button - saves without deducting stock
                if (posState.isEditingSavedOrder || posState.hasActiveTable) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandAccentSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        FaIcon(
                          posState.hasActiveTable
                              ? FontAwesomeIcons.chair
                              : FontAwesomeIcons.bookmark,
                          size: 12,
                          color: AppColors.brandAccent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            posState.isEditingSavedOrder
                                ? 'Mengedit: ${posState.activeSavedOrderLabel}'
                                : 'Meja aktif: ${posState.activeTableName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.captionMedium.copyWith(
                              color: AppColors.brandAccent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (posState.isEditingSavedOrder &&
                            posState.activeSavedOrderId != null) ...[
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () async {
                              final savedId = posState.activeSavedOrderId!;
                              final label =
                                  posState.activeSavedOrderLabel ?? 'Pesanan';
                              final confirmed = await showConfirmDialog(
                                context,
                                title: 'Batalkan Pesanan?',
                                message:
                                    'Pesanan tersimpan "$label" akan dihapus permanen${posState.hasActiveTable ? ' dan meja kembali Kosong' : ''}.',
                                confirmLabel: 'Ya, Batalkan',
                                destructive: true,
                              );
                              if (!confirmed || !context.mounted) return;
                              await ref
                                  .read(savedOrderRepositoryProvider)
                                  .deleteSavedOrder(savedId);
                              if (!context.mounted) return;
                              _customValueController.clear();
                              setState(() => _showCustomDiscount = false);
                              ref
                                  .read(posControllerProvider.notifier)
                                  .clearCart();
                              showAppToast(
                                context,
                                message: 'Pesanan "$label" dibatalkan.',
                                tone: AppToastTone.info,
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Text(
                                'Batalkan',
                                style: AppTextStyles.captionMedium.copyWith(
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            _customValueController.clear();
                            setState(() => _showCustomDiscount = false);
                            ref.read(posControllerProvider.notifier).clearCart();
                            showAppToast(
                              context,
                              message: 'Keluar dari pesanan tersimpan.',
                              tone: AppToastTone.info,
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Text(
                              'Keluar',
                              style: AppTextStyles.captionMedium.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                TouchButton(
                  label: posState.isEditingSavedOrder
                      ? 'Update Pesanan'
                      : 'Simpan Pesanan',
                  icon: FontAwesomeIcons.bookmark,
                  variant: TouchButtonVariant.outline,
                  minHeight: 42,
                  expanded: true,
                  onPressed: posState.canCheckout ? _handleSaveOrder : null,
                ),
                const SizedBox(height: 10),

                // Checkout Buttons (Cash & QRIS) - disabled when cart empty or discount invalid
                Row(
                  children: [
                    Expanded(
                      child: TouchButton(
                        label: 'Cash',
                        icon: FontAwesomeIcons.moneyBillWave,
                        variant: TouchButtonVariant.success,
                        minHeight: 50,
                        expanded: true,
                        onPressed: posState.canCheckout ? widget.onPayCash : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TouchButton(
                        label: 'QRIS',
                        icon: FontAwesomeIcons.qrcode,
                        variant: TouchButtonVariant.info,
                        minHeight: 50,
                        expanded: true,
                        onPressed: posState.canCheckout ? widget.onPayQris : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyIconButton extends StatelessWidget {
  const _QtyIconButton({
    required this.icon,
    required this.onTap,
  });

  final FaIconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border),
          ),
          alignment: Alignment.center,
          child: FaIcon(
            icon,
            size: 10,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _DiscountChip extends StatelessWidget {
  const _DiscountChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final FaIconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: selected
          ? AppColors.successSoft
          : enabled
              ? AppColors.surface
              : AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? AppColors.success
                  : enabled
                      ? AppColors.borderStrong
                      : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                FaIcon(
                  icon,
                  size: 11,
                  color: selected
                      ? AppColors.success
                      : enabled
                          ? AppColors.textSecondary
                          : AppColors.textMuted,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: AppTextStyles.captionMedium.copyWith(
                  color: selected
                      ? AppColors.success
                      : enabled
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeSwitchChip extends StatelessWidget {
  const _ModeSwitchChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: AppTextStyles.captionMedium.copyWith(
            color: selected ? Colors.white : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
