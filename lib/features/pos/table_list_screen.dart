import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/order_type_toggle.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/repositories/backup_repository.dart';
import '../../data/repositories/saved_order_repository.dart';
import '../../data/repositories/shift_repository.dart';
import '../../data/repositories/table_repository.dart';
import '../auth/auth_controller.dart';
import 'pos_controller.dart';
import 'widgets/pos_top_bar.dart';
import 'widgets/shift_modals.dart';

enum _TableFilter { all, empty, occupied }

class TableListScreen extends ConsumerStatefulWidget {
  const TableListScreen({super.key});

  @override
  ConsumerState<TableListScreen> createState() => _TableListScreenState();
}

class _TableListScreenState extends ConsumerState<TableListScreen> {
  _TableFilter _filter = _TableFilter.all;
  String _searchQuery = '';

  bool _ensureShiftOpen() {
    final activeShift = ref.read(activeShiftProvider).value;
    if (activeShift == null) {
      showAppToast(
        context,
        message: 'Buka shift terlebih dahulu sebelum membuat pesanan.',
        tone: AppToastTone.warning,
      );
      showOpenShiftModal(context);
      return false;
    }
    return true;
  }

  void _openTable(DiningTableWithBill entry) {
    if (!_ensureShiftOpen()) return;
    final posCtrl = ref.read(posControllerProvider.notifier);
    if (entry.activeBill != null) {
      final products = ref.read(activeProductsProvider).value ?? const [];
      final bundles = ref.read(activeBundlesProvider).value ?? const [];
      posCtrl.loadSavedOrder(
        entry.activeBill!,
        catalogProducts: products,
        catalogBundles: bundles,
      );
    } else {
      posCtrl.selectTableForNewOrder(entry.table);
    }
    context.go('/pos');
  }

  void _openSavedOrder(SavedOrderWithItems saved) {
    if (!_ensureShiftOpen()) return;
    final products = ref.read(activeProductsProvider).value ?? const [];
    final bundles = ref.read(activeBundlesProvider).value ?? const [];
    ref.read(posControllerProvider.notifier).loadSavedOrder(
          saved,
          catalogProducts: products,
          catalogBundles: bundles,
        );
    context.go('/pos');
  }

  Future<void> _confirmCancelSavedOrder(
    SavedOrderWithItems saved, {
    String? tableName,
  }) async {
    final targetLabel = tableName ?? saved.order.label;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Batalkan Pesanan?',
      message: tableName != null
          ? 'Pesanan tersimpan di $tableName (${saved.totalQty} item, ${formatRupiah(saved.totalAmount)}) akan dihapus dan meja kembali berstatus Kosong.'
          : 'Pesanan tersimpan "${saved.order.label}" (${saved.totalQty} item, ${formatRupiah(saved.totalAmount)}) akan dihapus permanen.',
      confirmLabel: 'Ya, Batalkan',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    await ref.read(savedOrderRepositoryProvider).deleteSavedOrder(saved.order.id);
    if (!mounted) return;

    final posState = ref.read(posControllerProvider);
    if (posState.activeSavedOrderId == saved.order.id) {
      ref.read(posControllerProvider.notifier).clearCart();
    }
    showAppToast(
      context,
      message: 'Pesanan "$targetLabel" berhasil dibatalkan.',
      tone: AppToastTone.info,
    );
  }

  void _startWithoutTable(OrderType type) {
    if (!_ensureShiftOpen()) return;
    ref
        .read(posControllerProvider.notifier)
        .startOrderWithoutTable(orderType: type);
    context.go('/pos');
  }

  @override
  Widget build(BuildContext context) {
    final allTables = ref.watch(tablesWithBillsProvider);
    final allSavedOrders =
        ref.watch(savedOrdersProvider).value ?? const <SavedOrderWithItems>[];
    final shiftAsync = ref.watch(activeShiftProvider);
    final needsOpening = shiftAsync.hasValue && shiftAsync.value == null;
    final isAdmin = ref.watch(authControllerProvider).session?.isAdmin ?? false;
    final showBackupReminder =
        isAdmin && (ref.watch(backupReminderDueProvider).value ?? false);
    final s = AppStrings.of(context);
    final isCompact = isCompactMobileContext(context);

    final emptyCount = allTables.where((t) => !t.isOccupied).length;
    final occupiedCount = allTables.where((t) => t.isOccupied).length;

    final query = _searchQuery.trim().toLowerCase();
    final unassignedBills = allSavedOrders.where((saved) {
      if (saved.order.tableId != null) return false;
      if (_filter == _TableFilter.empty) return false;
      if (query.isNotEmpty) {
        final labelMatch = saved.order.label.toLowerCase().contains(query);
        final typeLabel =
            saved.order.orderType == 'online' ? 'online' : 'take away';
        return labelMatch || typeLabel.contains(query);
      }
      return true;
    }).toList();
    final filtered = allTables.where((entry) {
      if (_filter == _TableFilter.empty && entry.isOccupied) return false;
      if (_filter == _TableFilter.occupied && !entry.isOccupied) return false;
      if (query.isNotEmpty) {
        final nameMatch = entry.table.name.toLowerCase().contains(query);
        final areaMatch = entry.table.area.toLowerCase().contains(query);
        final billMatch =
            (entry.activeBill?.order.label.toLowerCase().contains(query) ??
                false);
        return nameMatch || areaMatch || billMatch;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
          const PosTopBar(isTableList: true),
          if (needsOpening)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 12 : 20,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.warning.withValues(alpha: 0.28),
                  ),
                ),
              ),
              child: Row(
                children: [
                  const FaIcon(
                    FontAwesomeIcons.cashRegister,
                    size: 14,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isCompact
                          ? s.shiftNotOpenBannerCompact
                          : s.shiftNotOpenBanner,
                      style: AppTextStyles.captionMedium.copyWith(
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TouchButton(
                    label: isCompact ? s.openShift : s.openShiftNow,
                    variant: TouchButtonVariant.accent,
                    minHeight: 34,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    onPressed: () => showOpenShiftModal(context),
                  ),
                ],
              ),
            ),
          if (showBackupReminder)
            Container(
              key: const Key('backup_reminder_banner'),
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 12 : 20,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.infoSoft,
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.info.withValues(alpha: 0.28),
                  ),
                ),
              ),
              child: Row(
                children: [
                  const FaIcon(
                    FontAwesomeIcons.database,
                    size: 13,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isCompact
                          ? s.backupReminderBannerCompact
                          : s.backupReminderBanner,
                      style: AppTextStyles.captionMedium.copyWith(
                        color: AppColors.info,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  TextButton(
                    onPressed: () => ref
                        .read(backupRepositoryProvider)
                        .snoozeBackupReminder(),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      s.later,
                      style: AppTextStyles.captionMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  TouchButton(
                    label: isCompact ? 'Backup' : s.backupNow,
                    variant: TouchButtonVariant.info,
                    minHeight: 32,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    onPressed: () => context.go('/cms/settings'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isCompact ? 14 : 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header (+ Desktop/Tablet Quick Actions)
                      if (isCompact) ...[
                        Text(s.tableList, style: AppTextStyles.h1),
                        const SizedBox(height: 2),
                        Text(
                          s.tableListSubtitleCompact,
                          style: AppTextStyles.caption,
                        ),
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.tableList, style: AppTextStyles.h1),
                                  const SizedBox(height: 2),
                                  Text(
                                    s.tableListSubtitle,
                                    style: AppTextStyles.caption,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Opacity(
                              opacity: needsOpening ? 0.55 : 1.0,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _OutlinedTealButton(
                                    label: s.orderOnline,
                                    onPressed: () =>
                                        _startWithoutTable(OrderType.online),
                                  ),
                                  const SizedBox(width: 10),
                                  _EspressoPrimaryButton(
                                    key: const Key('table_list_take_away_btn'),
                                    label: s.takeAwayBtn,
                                    showChevron: true,
                                    onPressed: () =>
                                        _startWithoutTable(OrderType.dineIn),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                      const SizedBox(height: 14),

                      // Filter Pills + Search Bar
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _EspressoFilterPill(
                                label: isCompact
                                    ? '${s.allShort} (${allTables.length})'
                                    : '${s.allTables} (${allTables.length})',
                                selected: _filter == _TableFilter.all,
                                onTap: () =>
                                    setState(() => _filter = _TableFilter.all),
                              ),
                              _EspressoFilterPill(
                                label: '${s.available} ($emptyCount)',
                                selected: _filter == _TableFilter.empty,
                                onTap: () => setState(
                                    () => _filter = _TableFilter.empty),
                              ),
                              _EspressoFilterPill(
                                label: isCompact
                                    ? 'Open Bill ($occupiedCount)'
                                    : '${s.occupiedOpenBill} ($occupiedCount)',
                                selected: _filter == _TableFilter.occupied,
                                onTap: () => setState(
                                    () => _filter = _TableFilter.occupied),
                              ),
                            ],
                          ),
                          if (!isCompact)
                            SizedBox(
                              width: 260,
                              child: TextField(
                                onChanged: (v) =>
                                    setState(() => _searchQuery = v),
                                decoration: InputDecoration(
                                  hintText: s.searchTableHint,
                                  prefixIcon: const Icon(Icons.search, size: 18),
                                  isDense: true,
                                ),
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Saved Online & Take Away Open Bills (no table assigned)
                      if (unassignedBills.isNotEmpty) ...[
                        _UnassignedBillsCard(
                          bills: unassignedBills,
                          isCompact: isCompact,
                          needsOpening: needsOpening,
                          onOpenBill: _openSavedOrder,
                          onCancelBill: (saved) =>
                              _confirmCancelSavedOrder(saved),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Table List Card
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Tablet/Desktop column header bar (matches Penpot 10)
                            if (!isCompact)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 11,
                                ),
                                decoration: const BoxDecoration(
                                  color: AppColors.bgCanvas,
                                  border: Border(
                                    bottom: BorderSide(color: AppColors.border),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 238,
                                      child: Text(
                                        s.colTableArea,
                                        style: AppTextStyles.captionMedium
                                            .copyWith(
                                          fontSize: 11,
                                          letterSpacing: 0.5,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        s.colStatusSummary,
                                        style: AppTextStyles.captionMedium
                                            .copyWith(
                                          fontSize: 11,
                                          letterSpacing: 0.5,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      s.colAction,
                                      style:
                                          AppTextStyles.captionMedium.copyWith(
                                        fontSize: 11,
                                        letterSpacing: 0.5,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (filtered.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(36),
                                child: Column(
                                  children: [
                                    const FaIcon(
                                      FontAwesomeIcons.chair,
                                      size: 28,
                                      color: AppColors.textMuted,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Tidak ada meja yang cocok',
                                      style: AppTextStyles.bodySemiBold,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Atur daftar meja di CMS Admin -> Meja atau ubah filter pencarian.',
                                      textAlign: TextAlign.center,
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                              )
                            else
                              ListView.separated(
                                padding: EdgeInsets.zero,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, idx) {
                                  final entry = filtered[idx];
                                  final occupied = entry.isOccupied;
                                  final bill = entry.activeBill;

                                  return Opacity(
                                    opacity: needsOpening ? 0.55 : 1.0,
                                    child: InkWell(
                                      onTap: () => _openTable(entry),
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: isCompact ? 12 : 18,
                                          vertical: isCompact ? 11 : 13,
                                        ),
                                        child: isCompact
                                            ? _buildMobileRow(
                                                entry, occupied, bill)
                                            : _buildDesktopRow(
                                                entry, occupied, bill),
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Mobile Sticky Bottom Action Bar (matches Penpot M17)
          if (isCompact)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Opacity(
                opacity: needsOpening ? 0.55 : 1.0,
                child: Row(
                  children: [
                    _OutlinedTealButton(
                      label: 'Online',
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      onPressed: () => _startWithoutTable(OrderType.online),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _EspressoPrimaryButton(
                        key: const Key('table_list_take_away_btn'),
                        label: '+ Pesanan Tanpa Meja',
                        height: 48,
                        onPressed: () => _startWithoutTable(OrderType.dineIn),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
        ),
      ),
    );
  }

  Widget _buildDesktopRow(
    DiningTableWithBill entry,
    bool occupied,
    SavedOrderWithItems? bill,
  ) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: occupied ? AppColors.brandAccent : AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            entry.badgeCode,
            style: AppTextStyles.bodySemiBold.copyWith(
              color: occupied ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 14),
        SizedBox(
          width: 180,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.table.name,
                style: AppTextStyles.bodySemiBold,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '${entry.table.area} · ${entry.table.capacity} ${AppStrings.of(context).isEn ? 'seats' : 'kursi'}',
                style: AppTextStyles.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(
                label: occupied
                    ? (AppStrings.of(context).isEn
                        ? 'Occupied · Open Bill'
                        : 'Terisi · Open Bill')
                    : AppStrings.of(context).available,
                tone: occupied ? StatusTone.accent : StatusTone.success,
              ),
              Text(
                occupied && bill != null
                    ? '${bill.totalQty} item · Total ${formatRupiah(bill.totalAmount)} · ${AppStrings.of(context).isEn ? 'In' : 'Masuk'} ${formatWaktu(bill.order.createdAt)}'
                    : AppStrings.of(context).availableForNewGuest,
                style: occupied
                    ? AppTextStyles.bodySemiBold
                    : AppTextStyles.caption,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (occupied && bill != null) ...[
          _CancelBillIconButton(
            tooltip: 'Batalkan Pesanan ${entry.table.name}',
            onPressed: () => _confirmCancelSavedOrder(
              bill,
              tableName: entry.table.name,
            ),
          ),
          const SizedBox(width: 8),
        ],
        _TableRowCta(
          label: occupied
              ? AppStrings.of(context).resumeOrder
              : AppStrings.of(context).selectAndOrder,
          occupied: occupied,
          showChevron: true,
          onPressed: () => _openTable(entry),
        ),
      ],
    );
  }

  /// Compact 1-row mobile table item matching Penpot M17.
  Widget _buildMobileRow(
    DiningTableWithBill entry,
    bool occupied,
    SavedOrderWithItems? bill,
  ) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: occupied ? AppColors.brandAccent : AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            entry.badgeCode,
            style: AppTextStyles.bodySemiBold.copyWith(
              color: occupied ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      entry.table.name,
                      style: AppTextStyles.bodySemiBold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  StatusPill(
                    label: occupied
                        ? 'Open Bill'
                        : AppStrings.of(context).available,
                    tone: occupied ? StatusTone.accent : StatusTone.success,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                occupied && bill != null
                    ? '${bill.totalQty} item · ${formatRupiah(bill.totalAmount)} · ${formatWaktu(bill.order.createdAt)}'
                    : '${entry.table.area} · ${entry.table.capacity} kursi',
                style: AppTextStyles.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (occupied && bill != null) ...[
          _CancelBillIconButton(
            tooltip: 'Batalkan Pesanan ${entry.table.name}',
            compact: true,
            onPressed: () => _confirmCancelSavedOrder(
              bill,
              tableName: entry.table.name,
            ),
          ),
          const SizedBox(width: 6),
        ],
        _TableRowCta(
          label: occupied
              ? AppStrings.of(context).resumeShort
              : AppStrings.of(context).selectShort,
          occupied: occupied,
          showChevron: false,
          compact: true,
          onPressed: () => _openTable(entry),
        ),
      ],
    );
  }
}

class _EspressoFilterPill extends StatelessWidget {
  const _EspressoFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandPrimary : AppColors.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.brandPrimary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.captionMedium.copyWith(
              color: selected ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlinedTealButton extends StatelessWidget {
  const _OutlinedTealButton({
    required this.label,
    required this.onPressed,
    this.height = 44,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final String label;
  final VoidCallback onPressed;
  final double height;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.info, width: 1.4),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTextStyles.bodySemiBold.copyWith(color: AppColors.info),
          ),
        ),
      ),
    );
  }
}

class _EspressoPrimaryButton extends StatelessWidget {
  const _EspressoPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.showChevron = false,
    this.height = 44,
  });

  final String label;
  final VoidCallback onPressed;
  final bool showChevron;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.brandPrimary,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySemiBold.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
              if (showChevron) ...[
                const SizedBox(width: 8),
                const FaIcon(
                  FontAwesomeIcons.chevronRight,
                  size: 11,
                  color: Colors.white,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TableRowCta extends StatelessWidget {
  const _TableRowCta({
    required this.label,
    required this.occupied,
    required this.onPressed,
    this.showChevron = false,
    this.compact = false,
  });

  final String label;
  final bool occupied;
  final VoidCallback onPressed;
  final bool showChevron;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: occupied ? AppColors.brandAccent : AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 16,
            vertical: compact ? 8 : 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: occupied ? AppColors.brandAccent : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTextStyles.captionMedium.copyWith(
                  color: occupied ? Colors.white : AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (showChevron) ...[
                const SizedBox(width: 6),
                FaIcon(
                  FontAwesomeIcons.chevronRight,
                  size: 10,
                  color: occupied ? Colors.white : AppColors.textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CancelBillIconButton extends StatelessWidget {
  const _CancelBillIconButton({
    required this.tooltip,
    required this.onPressed,
    this.compact = false,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 34.0 : 38.0;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.3),
              ),
            ),
            alignment: Alignment.center,
            child: FaIcon(
              FontAwesomeIcons.trashCan,
              size: compact ? 12 : 13,
              color: AppColors.danger,
            ),
          ),
        ),
      ),
    );
  }
}

class _UnassignedBillsCard extends StatelessWidget {
  const _UnassignedBillsCard({
    required this.bills,
    required this.isCompact,
    required this.needsOpening,
    required this.onOpenBill,
    required this.onCancelBill,
  });

  final List<SavedOrderWithItems> bills;
  final bool isCompact;
  final bool needsOpening;
  final ValueChanged<SavedOrderWithItems> onOpenBill;
  final ValueChanged<SavedOrderWithItems> onCancelBill;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.brandAccent.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 12 : 18,
              vertical: 11,
            ),
            decoration: const BoxDecoration(
              color: AppColors.brandAccentSoft,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                const FaIcon(
                  FontAwesomeIcons.bookmark,
                  size: 12,
                  color: AppColors.brandAccent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppStrings.of(context)
                        .savedOnlineTakeAwayHeader(bills.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionMedium.copyWith(
                      fontSize: 11,
                      letterSpacing: 0.4,
                      color: AppColors.brandAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ListView.separated(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: bills.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, idx) {
              final saved = bills[idx];
              final isOnline = saved.order.orderType == 'online';
              return Opacity(
                opacity: needsOpening ? 0.55 : 1.0,
                child: InkWell(
                  onTap: () => onOpenBill(saved),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 12 : 18,
                      vertical: isCompact ? 11 : 13,
                    ),
                    child: isCompact
                        ? Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isOnline
                                      ? AppColors.onlineSoft
                                      : AppColors.brandAccentSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: FaIcon(
                                  isOnline
                                      ? FontAwesomeIcons.bagShopping
                                      : FontAwesomeIcons.receipt,
                                  size: 15,
                                  color: isOnline
                                      ? AppColors.online
                                      : AppColors.brandAccent,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      saved.order.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodySemiBold,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${isOnline ? 'Online' : 'Take Away'} · ${saved.totalQty} item · ${formatRupiah(saved.totalAmount)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.textSecondary,
                                        fontFeatures: AppTextStyles.tabular,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _CancelBillIconButton(
                                tooltip: 'Batalkan Pesanan ${saved.order.label}',
                                compact: true,
                                onPressed: () => onCancelBill(saved),
                              ),
                              const SizedBox(width: 6),
                              _TableRowCta(
                                label: 'Lanjut',
                                occupied: true,
                                compact: true,
                                showChevron: true,
                                onPressed: () => onOpenBill(saved),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              SizedBox(
                                width: 238,
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: isOnline
                                            ? AppColors.onlineSoft
                                            : AppColors.brandAccentSoft,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      alignment: Alignment.center,
                                      child: FaIcon(
                                        isOnline
                                            ? FontAwesomeIcons.bagShopping
                                            : FontAwesomeIcons.receipt,
                                        size: 16,
                                        color: isOnline
                                            ? AppColors.online
                                            : AppColors.brandAccent,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            saved.order.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodySemiBold,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${AppStrings.of(context).isEn ? 'Saved' : 'Disimpan'} ${formatWaktu(saved.order.updatedAt)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.caption,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Wrap(
                                  spacing: 10,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    StatusPill(
                                      label: isOnline ? 'Online' : 'Take Away',
                                      tone: isOnline
                                          ? StatusTone.online
                                          : StatusTone.accent,
                                    ),
                                    Text(
                                      '${saved.totalQty} item · ${formatRupiah(saved.totalAmount)}',
                                      style: AppTextStyles.bodySemiBold.copyWith(
                                        fontFeatures: AppTextStyles.tabular,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              _CancelBillIconButton(
                                tooltip: 'Batalkan Pesanan ${saved.order.label}',
                                onPressed: () => onCancelBill(saved),
                              ),
                              const SizedBox(width: 8),
                              _TableRowCta(
                                label: AppStrings.of(context).resumeBill,
                                occupied: true,
                                showChevron: true,
                                onPressed: () => onOpenBill(saved),
                              ),
                            ],
                          ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
