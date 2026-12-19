import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/screen_layout.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/repositories/saved_order_repository.dart';
import '../pos_controller.dart';

/// Prompts the cashier for an optional Customer Name / Table Number label
/// before saving the current cart as an Open Bill.
/// Returns `null` if cancelled, or the entered string (possibly empty for auto-label).
Future<String?> showSaveOrderLabelDialog(
  BuildContext context, {
  String initialLabel = '',
  bool isUpdating = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _SaveOrderLabelDialog(
      initialLabel: initialLabel,
      isUpdating: isUpdating,
    ),
  );
}

class _SaveOrderLabelDialog extends StatefulWidget {
  const _SaveOrderLabelDialog({
    required this.initialLabel,
    required this.isUpdating,
  });

  final String initialLabel;
  final bool isUpdating;

  @override
  State<_SaveOrderLabelDialog> createState() => _SaveOrderLabelDialogState();
}

class _SaveOrderLabelDialogState extends State<_SaveOrderLabelDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialLabel);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = isCompactMobileContext(context);
    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.all(14)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.brandAccentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const FaIcon(
                      FontAwesomeIcons.bookmark,
                      size: 16,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isUpdating
                              ? 'Perbarui Pesanan Tersimpan'
                              : (AppStrings.of(context).isEn
                                  ? 'Save Order (Open Bill)'
                                  : 'Simpan Pesanan (Open Bill)'),
                          style: AppTextStyles.h2,
                        ),
                        Text(
                          'Stok baru dipotong saat pesanan dibayar lunas.',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (v) => Navigator.of(context).pop(v),
                decoration: const InputDecoration(
                  labelText: 'Nama Pelanggan / No. Meja (Opsional)',
                  hintText: 'Contoh: Meja 3, Budi, Takeaway...',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Kosongkan jika ingin diberi nama otomatis (Pesanan #1, #2, dst).',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: TouchButton(
                      label: AppStrings.of(context).cancel,
                      variant: TouchButtonVariant.outline,
                      expanded: true,
                      onPressed: () => Navigator.of(context).pop(null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TouchButton(
                      label: widget.isUpdating
                          ? AppStrings.of(context).updateOrder
                          : AppStrings.of(context).saveOrder,
                      icon: FontAwesomeIcons.bookmark,
                      variant: TouchButtonVariant.primary,
                      expanded: true,
                      onPressed: () => Navigator.of(context).pop(_ctrl.text),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the Saved Orders (Open Bill) list modal so cashiers can recall/edit/pay
/// or cancel any unpaid saved order.
Future<void> showSavedOrdersModal(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _SavedOrdersModal(),
  );
}

class _SavedOrdersModal extends ConsumerWidget {
  const _SavedOrdersModal();

  Future<void> _recallOrder(
    BuildContext context,
    WidgetRef ref,
    SavedOrderWithItems saved,
  ) async {
    final posState = ref.read(posControllerProvider);
    if (posState.items.isNotEmpty &&
        posState.activeSavedOrderId != saved.order.id) {
      final confirm = await showConfirmDialog(
        context,
        title: 'Ganti Keranjang Aktif?',
        message:
            'Keranjang saat ini masih berisi ${posState.totalItemCount} item. Membuka "${saved.order.label}" akan mengganti isi keranjang sementara.',
        confirmLabel: 'Ya, Buka Pesanan',
      );
      if (confirm != true || !context.mounted) return;
    }

    final products = ref.read(activeProductsProvider).value ?? const [];
    final bundles = ref.read(activeBundlesProvider).value ?? const [];
    ref.read(posControllerProvider.notifier).loadSavedOrder(
          saved,
          catalogProducts: products,
          catalogBundles: bundles,
        );
    if (context.mounted) {
      Navigator.of(context).pop();
      showAppToast(
        context,
        message: 'Pesanan "${saved.order.label}" dimuat ke keranjang.',
        tone: AppToastTone.success,
      );
    }
  }

  Future<void> _deleteOrder(
    BuildContext context,
    WidgetRef ref,
    SavedOrderWithItems saved,
  ) async {
    final confirm = await showConfirmDialog(
      context,
      title: 'Hapus Pesanan Tersimpan?',
      message:
          'Pesanan "${saved.order.label}" (${saved.totalQty} item - ${formatRupiah(saved.totalAmount)}) akan dihapus. Stok tidak terpengaruh.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (confirm != true || !context.mounted) return;

    await ref.read(savedOrderRepositoryProvider).deleteSavedOrder(saved.order.id);
    final posState = ref.read(posControllerProvider);
    if (posState.activeSavedOrderId == saved.order.id) {
      ref.read(posControllerProvider.notifier).clearCart();
    }
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Pesanan "${saved.order.label}" dihapus.',
        tone: AppToastTone.info,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedAsync = ref.watch(savedOrdersProvider);
    final activeSavedId = ref.watch(posControllerProvider).activeSavedOrderId;
    final compact = isCompactMobileContext(context);

    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.brandAccentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const FaIcon(
                      FontAwesomeIcons.bookmark,
                      size: 16,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pesanan Tersimpan', style: AppTextStyles.h2),
                        Text(
                          'Pilih pesanan untuk tambah menu atau lanjut bayar.',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: savedAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Gagal memuat pesanan: $e'),
                  ),
                  data: (orders) {
                    if (orders.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const FaIcon(
                              FontAwesomeIcons.bookmark,
                              size: 32,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Belum ada pesanan tersimpan',
                              style: AppTextStyles.bodySemiBold,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Gunakan tombol Simpan di keranjang untuk menahan pesanan tanpa langsung bayar.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, idx) {
                        final item = orders[idx];
                        final isEditing = activeSavedId == item.order.id;
                        final previewItems = item.items
                            .take(3)
                            .map((l) => '${l.qty}x ${l.itemName}')
                            .join(', ');
                        final moreCount = item.items.length > 3
                            ? ' +${item.items.length - 3} lainnya'
                            : '';

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isEditing
                                  ? AppColors.brandPrimary
                                  : AppColors.border,
                              width: isEditing ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.order.label,
                                      style: AppTextStyles.bodySemiBold,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  StatusPill(
                                    label: item.order.orderType == 'online'
                                        ? 'Online'
                                        : 'Dine In',
                                    tone: item.order.orderType == 'online'
                                        ? StatusTone.info
                                        : StatusTone.neutral,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$previewItems$moreCount',
                                style: AppTextStyles.caption,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          formatRupiah(item.totalAmount),
                                          style: AppTextStyles.bodySemiBold
                                              .copyWith(
                                            color: AppColors.brandPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${item.totalQty} item • ${formatWaktu(item.order.updatedAt)} • ${item.order.cashierName}',
                                          style: AppTextStyles.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Hapus Pesanan',
                                    icon: const FaIcon(
                                      FontAwesomeIcons.trashCan,
                                      size: 15,
                                      color: AppColors.danger,
                                    ),
                                    onPressed: () =>
                                        _deleteOrder(context, ref, item),
                                  ),
                                  const SizedBox(width: 4),
                                  TouchButton(
                                    label: isEditing ? 'Sedang Dibuka' : 'Buka',
                                    icon: FontAwesomeIcons.arrowRightToBracket,
                                    variant: isEditing
                                        ? TouchButtonVariant.outline
                                        : TouchButtonVariant.primary,
                                    onPressed: () =>
                                        _recallOrder(context, ref, item),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
