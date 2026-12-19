import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/screen_layout.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/db/app_database.dart';
import '../../../data/repositories/pos_repository.dart';
import 'transaction_detail_modal.dart';

final _todayTransactionsProvider = StreamProvider<List<Transaction>>((ref) {
  return ref.watch(posRepositoryProvider).watchTodayTransactions();
});

Future<void> showTodayHistoryModal(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _TodayHistoryModal(),
  );
}

class _TodayHistoryModal extends ConsumerWidget {
  const _TodayHistoryModal();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txAsync = ref.watch(_todayTransactionsProvider);
    final list = txAsync.value ?? const <Transaction>[];
    final isCompact = isCompactMobileContext(context);

    return Dialog(
      insetPadding: isCompact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                isCompact ? 16 : 22,
                isCompact ? 14 : 18,
                isCompact ? 8 : 14,
                12,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: const FaIcon(
                      FontAwesomeIcons.receipt,
                      size: 15,
                      color: AppColors.brandPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.of(context).isEn
                              ? "Today's Transactions"
                              : 'Riwayat Transaksi Hari Ini',
                          style: AppTextStyles.h2,
                        ),
                        Text(
                          'Ketuk nota untuk melihat detail atau melakukan Void Bill',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: txAsync.isLoading && list.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : list.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              'Belum ada transaksi hari ini.',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: list.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final tx = list[idx];
                            final isVoided = tx.status == 'voided';
                            return Material(
                              color: isVoided
                                  ? AppColors.dangerSoft.withValues(alpha: 0.45)
                                  : AppColors.surfaceHover,
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                onTap: () =>
                                    showTransactionDetailModal(context, tx),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isVoided
                                          ? AppColors.danger
                                              .withValues(alpha: 0.35)
                                          : AppColors.border,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  tx.invoiceNo,
                                                  style: AppTextStyles
                                                      .numericBody
                                                      .copyWith(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize:
                                                        isCompact ? 12 : null,
                                                  ),
                                                ),
                                                if (isVoided)
                                                  const StatusPill(
                                                    label: 'VOID',
                                                    tone: StatusTone.danger,
                                                  )
                                                else
                                                  StatusPill(
                                                    label: tx.paymentMethod ==
                                                            'cash'
                                                        ? 'Cash'
                                                        : 'QRIS',
                                                    tone: tx.paymentMethod ==
                                                            'cash'
                                                        ? StatusTone.success
                                                        : StatusTone.info,
                                                  ),
                                                StatusPill(
                                                  label:
                                                      tx.orderType == 'online'
                                                          ? 'Online'
                                                          : 'Dine In',
                                                  tone: tx.orderType == 'online'
                                                      ? StatusTone.online
                                                      : StatusTone.neutral,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${formatWaktu(tx.createdAt)} • Kasir: ${tx.cashierName}${isVoided && tx.voidReason.isNotEmpty ? ' • Alasan: ${tx.voidReason}' : ''}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.numericCaption,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        formatRupiah(tx.totalAmount),
                                        style: AppTextStyles.priceMedium
                                            .copyWith(
                                          color: isVoided
                                              ? AppColors.danger
                                              : AppColors.brandPrimary,
                                          decoration: isVoided
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
