import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/order_type_toggle.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/repositories/table_repository.dart';
import 'pos_controller.dart';
import 'widgets/pos_top_bar.dart';

enum _TableFilter { all, empty, occupied }

class TableListScreen extends ConsumerStatefulWidget {
  const TableListScreen({super.key});

  @override
  ConsumerState<TableListScreen> createState() => _TableListScreenState();
}

class _TableListScreenState extends ConsumerState<TableListScreen> {
  _TableFilter _filter = _TableFilter.all;
  String _searchQuery = '';

  void _openTable(DiningTableWithBill entry) {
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

  void _startWithoutTable(OrderType type) {
    ref
        .read(posControllerProvider.notifier)
        .startOrderWithoutTable(orderType: type);
    context.go('/pos');
  }

  @override
  Widget build(BuildContext context) {
    final allTables = ref.watch(tablesWithBillsProvider);
    final isCompact = isCompactMobileContext(context);

    final emptyCount = allTables.where((t) => !t.isOccupied).length;
    final occupiedCount = allTables.where((t) => t.isOccupied).length;

    final query = _searchQuery.trim().toLowerCase();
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
      body: Column(
        children: [
          const PosTopBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isCompact ? 14 : 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header + Quick Actions (Order Online & Take Away)
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Daftar Meja', style: AppTextStyles.h1),
                              Text(
                                'Pilih meja untuk Dine In, lanjutkan Open Bill aktif, atau buat pesanan tanpa meja.',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              TouchButton(
                                label: 'Order Online',
                                icon: FontAwesomeIcons.motorcycle,
                                variant: TouchButtonVariant.outline,
                                onPressed: () =>
                                    _startWithoutTable(OrderType.online),
                              ),
                              TouchButton(
                                key: const Key('table_list_take_away_btn'),
                                label: isCompact
                                    ? 'Take Away'
                                    : 'Pesanan Tanpa Meja (Take Away)',
                                icon: FontAwesomeIcons.bagShopping,
                                variant: TouchButtonVariant.primary,
                                onPressed: () =>
                                    _startWithoutTable(OrderType.dineIn),
                              ),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Filter Chips + Search Bar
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
                              ChoiceChip(
                                label: Text('Semua Meja (${allTables.length})'),
                                selected: _filter == _TableFilter.all,
                                onSelected: (_) =>
                                    setState(() => _filter = _TableFilter.all),
                              ),
                              ChoiceChip(
                                label: Text('Kosong ($emptyCount)'),
                                selected: _filter == _TableFilter.empty,
                                onSelected: (_) => setState(
                                    () => _filter = _TableFilter.empty),
                              ),
                              ChoiceChip(
                                label:
                                    Text('Terisi / Open Bill ($occupiedCount)'),
                                selected: _filter == _TableFilter.occupied,
                                onSelected: (_) => setState(
                                    () => _filter = _TableFilter.occupied),
                              ),
                            ],
                          ),
                          SizedBox(
                            width: isCompact ? double.infinity : 280,
                            child: TextField(
                              onChanged: (v) =>
                                  setState(() => _searchQuery = v),
                              decoration: const InputDecoration(
                                hintText: 'Cari nomor atau area meja...',
                                prefixIcon: Icon(Icons.search, size: 18),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Table List Card
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: filtered.isEmpty
                            ? Padding(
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
                            : ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, idx) {
                                  final entry = filtered[idx];
                                  final occupied = entry.isOccupied;
                                  final bill = entry.activeBill;

                                  return InkWell(
                                    onTap: () => _openTable(entry),
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isCompact ? 12 : 18,
                                        vertical: isCompact ? 12 : 14,
                                      ),
                                      child: isCompact
                                          ? _buildMobileRow(
                                              entry, occupied, bill)
                                          : _buildDesktopRow(
                                              entry, occupied, bill),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopRow(
    DiningTableWithBill entry,
    bool occupied,
    dynamic bill,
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
                '${entry.table.area} • ${entry.table.capacity} Kursi',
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
                label: occupied ? 'Terisi · Open Bill' : 'Kosong',
                tone: occupied ? StatusTone.accent : StatusTone.success,
              ),
              Text(
                occupied && bill != null
                    ? '${bill.totalQty} item · Total ${formatRupiah(bill.totalAmount)} · Masuk ${formatWaktu(bill.order.createdAt)}'
                    : 'Tersedia untuk pelanggan baru',
                style: occupied
                    ? AppTextStyles.bodySemiBold
                    : AppTextStyles.caption,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        TouchButton(
          label: occupied ? 'Lanjut Input Menu' : 'Pilih & Input Menu',
          icon: FontAwesomeIcons.chevronRight,
          variant:
              occupied ? TouchButtonVariant.accent : TouchButtonVariant.outline,
          onPressed: () => _openTable(entry),
        ),
      ],
    );
  }

  Widget _buildMobileRow(
    DiningTableWithBill entry,
    bool occupied,
    dynamic bill,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color:
                    occupied ? AppColors.brandAccent : AppColors.surfaceSubtle,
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
                  Text(
                    entry.table.name,
                    style: AppTextStyles.bodySemiBold,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${entry.table.area} • ${entry.table.capacity} Kursi',
                    style: AppTextStyles.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            StatusPill(
              label: occupied ? 'Terisi' : 'Kosong',
              tone: occupied ? StatusTone.accent : StatusTone.success,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                occupied && bill != null
                    ? '${bill.totalQty} item · ${formatRupiah(bill.totalAmount)}'
                    : 'Tersedia untuk pelanggan baru',
                style: occupied
                    ? AppTextStyles.bodySemiBold
                    : AppTextStyles.caption,
              ),
            ),
            TouchButton(
              label: occupied ? 'Lanjut' : 'Pilih',
              icon: FontAwesomeIcons.chevronRight,
              variant: occupied
                  ? TouchButtonVariant.accent
                  : TouchButtonVariant.outline,
              minHeight: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              onPressed: () => _openTable(entry),
            ),
          ],
        ),
      ],
    );
  }
}
