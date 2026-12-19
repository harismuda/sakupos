import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/backup_repository.dart';
import '../../data/repositories/finance_repository.dart';
import '../../data/repositories/shift_repository.dart';
import '../pos/widgets/shift_modals.dart';
import '../pos/widgets/transaction_detail_modal.dart';

enum _ReportPreset {
  today('Hari Ini'),
  last7Days('7 Hari Terakhir'),
  thisMonth('Bulan Ini'),
  custom('Custom Range');

  const _ReportPreset(this.label);
  final String label;
}

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  _ReportPreset _preset = _ReportPreset.today;
  late DateTime _startDate;
  late DateTime _endDate;
  bool _exporting = false;
  final GlobalKey _shiftHistoryKey = GlobalKey();

  void _scrollToShiftHistory() {
    final ctx = _shiftHistoryKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _applyPreset(_ReportPreset.today, setStateNow: false);
  }

  void _applyPreset(_ReportPreset preset, {bool setStateNow = true}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    late DateTime start;
    late DateTime end;

    switch (preset) {
      case _ReportPreset.today:
        start = today;
        end = today;
      case _ReportPreset.last7Days:
        start = today.subtract(const Duration(days: 6));
        end = today;
      case _ReportPreset.thisMonth:
        start = DateTime(today.year, today.month, 1);
        end = today;
      case _ReportPreset.custom:
        start = _startDate;
        end = _endDate;
    }

    if (setStateNow) {
      setState(() {
        _preset = preset;
        _startDate = start;
        _endDate = end;
      });
    } else {
      _preset = preset;
      _startDate = start;
      _endDate = end;
    }
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      locale: const Locale('id', 'ID'),
    );
    if (picked != null) {
      setState(() {
        _preset = _ReportPreset.custom;
        _startDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        _endDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
        );
      });
    }
  }

  Future<void> _exportCsv(
    FinancialReportData report,
    List<CashierShift> shifts,
  ) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final exportedPath =
          await ref.read(backupRepositoryProvider).exportReportCsv(
                report: report,
                startDate: _startDate,
                endDate: _endDate,
                shifts: shifts,
              );
      if (mounted) {
        showAppToast(
          context,
          message: 'Laporan CSV diekspor: $exportedPath',
          tone: AppToastTone.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Gagal ekspor CSV: $e',
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _openTransactionDetail(Transaction tx) async {
    await showTransactionDetailModal(context, tx);
  }

  @override
  Widget build(BuildContext context) {
    final financeRepo = ref.watch(financeRepositoryProvider);

    return StreamBuilder<FinancialReportData>(
      stream: financeRepo.watchReport(
        startDate: _startDate,
        endDate: _endDate,
      ),
      builder: (context, snapshot) {
        final report = snapshot.data ??
            const FinancialReportData(
              totalIncome: 0,
              totalExpenses: 0,
              netProfit: 0,
              transactionCount: 0,
              cashAmount: 0,
              qrisAmount: 0,
              cashCount: 0,
              qrisCount: 0,
              dineInAmount: 0,
              onlineAmount: 0,
              dineInCount: 0,
              onlineCount: 0,
              transactions: [],
              expenses: [],
            );

        final isCompact = isCompactMobileContext(context);
        final allShifts = ref.watch(shiftHistoryProvider).value ?? const [];
        final periodStart =
            DateTime(_startDate.year, _startDate.month, _startDate.day);
        final periodEnd = DateTime(
          _endDate.year,
          _endDate.month,
          _endDate.day,
          23,
          59,
          59,
          999,
        );
        final periodShifts = allShifts.where((s) {
          final refTime = s.closedAt ?? s.openedAt;
          return !refTime.isBefore(periodStart) && !refTime.isAfter(periodEnd);
        }).toList();

        return SingleChildScrollView(
          padding: EdgeInsets.all(isCompact ? 14 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.of(context).isEn
                            ? 'Financial Reports'
                            : 'Laporan Keuangan',
                        style: AppTextStyles.h1,
                      ),
                      Text(
                        'Periode: ${formatTanggalId(_startDate)} - ${formatTanggalId(_endDate)}',
                        style: AppTextStyles.numericCaption,
                      ),
                    ],
                  ),
                  TouchButton(
                    label: 'Export CSV',
                    icon: FontAwesomeIcons.chartLine,
                    variant: TouchButtonVariant.primary,
                    loading: _exporting,
                    onPressed: () => _exportCsv(report, periodShifts),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Period Filter Pills
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _ReportPreset.values)
                    _PeriodChip(
                      label: p == _ReportPreset.custom &&
                              _preset == _ReportPreset.custom
                          ? '${formatTanggalId(_startDate)} - ${formatTanggalId(_endDate)}'
                          : p.label,
                      icon: p == _ReportPreset.custom
                          ? FontAwesomeIcons.calendar
                          : null,
                      selected: _preset == p,
                      onTap: () {
                        if (p == _ReportPreset.custom) {
                          _pickCustomRange();
                        } else {
                          _applyPreset(p);
                        }
                      },
                    ),
                ],
              ),

              const SizedBox(height: 18),

              // 3 Main KPI Cards
              LayoutBuilder(
                builder: (context, constraints) {
                  final stacked = constraints.maxWidth < 680;
                  final cards = [
                    _KpiCard(
                      title: 'Total Pemasukan',
                      amount: report.totalIncome,
                      subtitle: report.voidedCount > 0
                          ? '${report.transactionCount} lunas • ${report.voidedCount} void'
                          : '${report.transactionCount} transaksi lunas',
                      color: AppColors.success,
                      bgTint: AppColors.successSoft,
                    ),
                    _KpiCard(
                      title: 'Total Pengeluaran',
                      amount: report.totalExpenses,
                      subtitle: '${report.expenses.length} catatan biaya',
                      color: AppColors.danger,
                      bgTint: AppColors.dangerSoft,
                    ),
                    _KpiCard(
                      title: 'Selisih Bersih',
                      amount: report.netProfit,
                      subtitle: 'Pemasukan dikurangi pengeluaran',
                      color: report.netProfit >= 0
                          ? AppColors.brandPrimary
                          : AppColors.danger,
                      bgTint: AppColors.surfaceHover,
                    ),
                  ];

                  if (stacked) {
                    return Column(
                      children: [
                        cards[0],
                        const SizedBox(height: 10),
                        cards[1],
                        const SizedBox(height: 10),
                        cards[2],
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[1]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[2]),
                    ],
                  );
                },
              ),

              const SizedBox(height: 16),

              // Prominent Shift Cash Drawer Reconciliation Card (Issue #32)
              _CashDrawerReconciliationCard(
                shifts: periodShifts,
                onViewHistory: _scrollToShiftHistory,
              ),

              const SizedBox(height: 16),

              // 2 Breakdown Cards: Payment Method & Order Type
              LayoutBuilder(
                builder: (context, constraints) {
                  final stacked = constraints.maxWidth < 700;
                  final payCard = _BreakdownCard(
                    title: 'Metode Pembayaran',
                    firstLabel: 'Cash',
                    firstAmount: report.cashAmount,
                    firstPercent: report.cashPercent,
                    firstCount: report.cashCount,
                    firstColor: AppColors.success,
                    secondLabel: 'QRIS',
                    secondAmount: report.qrisAmount,
                    secondPercent: report.qrisPercent,
                    secondCount: report.qrisCount,
                    secondColor: AppColors.info,
                  );
                  final orderCard = _BreakdownCard(
                    title: 'Tipe Pesanan',
                    firstLabel: 'Dine In',
                    firstAmount: report.dineInAmount,
                    firstPercent: report.dineInPercent,
                    firstCount: report.dineInCount,
                    firstColor: AppColors.brandPrimary,
                    secondLabel: 'Online',
                    secondAmount: report.onlineAmount,
                    secondPercent: report.onlinePercent,
                    secondCount: report.onlineCount,
                    secondColor: AppColors.online,
                  );

                  if (stacked) {
                    return Column(
                      children: [
                        payCard,
                        const SizedBox(height: 12),
                        orderCard,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: payCard),
                      const SizedBox(width: 14),
                      Expanded(child: orderCard),
                    ],
                  );
                },
              ),

              const SizedBox(height: 20),

              // Transaction Ledger
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        isCompact ? 14 : 18,
                        14,
                        isCompact ? 14 : 18,
                        12,
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('Riwayat Transaksi', style: AppTextStyles.h3),
                              StatusPill(
                                label: '${report.transactions.length} nota',
                                tabular: true,
                              ),
                            ],
                          ),
                          Text(
                            'Ketuk baris untuk detail / Void Nota',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    if (report.transactions.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            'Belum ada transaksi pada periode ini.',
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      )
                    else if (isCompact)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            for (var i = 0;
                                i < report.transactions.length;
                                i++) ...[
                              if (i > 0) const SizedBox(height: 8),
                              Builder(
                                builder: (_) {
                                  final tx = report.transactions[i];
                                  final isVoid = tx.status == 'voided';
                                  return Material(
                                    color: isVoid
                                        ? AppColors.dangerSoft
                                            .withValues(alpha: 0.45)
                                        : AppColors.surfaceHover,
                                    borderRadius: BorderRadius.circular(10),
                                    child: InkWell(
                                      onTap: () => _openTransactionDetail(tx),
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    tx.invoiceNo,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTextStyles
                                                        .numericBody
                                                        .copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  formatRupiah(tx.totalAmount),
                                                  style: AppTextStyles
                                                      .priceSmall
                                                      .copyWith(
                                                    decoration: isVoid
                                                        ? TextDecoration
                                                            .lineThrough
                                                        : null,
                                                    color: isVoid
                                                        ? AppColors.textMuted
                                                        : AppColors.textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  '${formatTanggalWaktuId(tx.createdAt)} · ${tx.cashierName}',
                                                  style: AppTextStyles
                                                      .numericCaption,
                                                ),
                                                StatusPill(
                                                  label:
                                                      isVoid ? 'VOID' : 'Lunas',
                                                  tone: isVoid
                                                      ? StatusTone.danger
                                                      : StatusTone.success,
                                                ),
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
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: constraints.maxWidth,
                              ),
                              child: DataTable(
                                columnSpacing: 28,
                                horizontalMargin: 20,
                            showCheckboxColumn: false,
                            headingRowColor: const WidgetStatePropertyAll(
                              AppColors.surfaceHover,
                            ),
                            columns: const [
                              DataColumn(label: Text('Waktu')),
                              DataColumn(label: Text('No. Nota')),
                              DataColumn(label: Text('Status')),
                              DataColumn(label: Text('Kasir')),
                              DataColumn(label: Text('Tipe')),
                              DataColumn(label: Text('Metode')),
                              DataColumn(label: Text('Diskon'), numeric: true),
                              DataColumn(label: Text('Total'), numeric: true),
                            ],
                            rows: [
                              for (final tx in report.transactions)
                                DataRow(
                                  onSelectChanged: (_) =>
                                      _openTransactionDetail(tx),
                                  cells: [
                                    DataCell(
                                      Text(
                                        formatTanggalWaktuId(tx.createdAt),
                                        style: AppTextStyles.numericCaption,
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        tx.invoiceNo,
                                        style: AppTextStyles.numericBody
                                            .copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: tx.status == 'voided'
                                              ? AppColors.textMuted
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      StatusPill(
                                        label: tx.status == 'voided'
                                            ? 'VOID'
                                            : 'Lunas',
                                        tone: tx.status == 'voided'
                                            ? StatusTone.danger
                                            : StatusTone.success,
                                      ),
                                    ),
                                    DataCell(Text(tx.cashierName)),
                                    DataCell(
                                      StatusPill(
                                        label: tx.orderType == 'online'
                                            ? 'Online'
                                            : 'Dine In',
                                        tone: tx.orderType == 'online'
                                            ? StatusTone.online
                                            : StatusTone.neutral,
                                      ),
                                    ),
                                    DataCell(
                                      StatusPill(
                                        label: tx.paymentMethod == 'cash'
                                            ? 'Cash'
                                            : 'QRIS',
                                        tone: tx.paymentMethod == 'cash'
                                            ? StatusTone.success
                                            : StatusTone.info,
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        tx.discountAmount > 0
                                            ? '-${formatRupiah(tx.discountAmount)}'
                                            : '-',
                                        style: AppTextStyles.numericCaption
                                            .copyWith(
                                          color: tx.discountAmount > 0
                                              ? AppColors.success
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatRupiah(tx.totalAmount),
                                        style: AppTextStyles.priceSmall.copyWith(
                                          color: tx.status == 'voided'
                                              ? AppColors.danger
                                              : AppColors.textPrimary,
                                          decoration: tx.status == 'voided'
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                        },
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Riwayat Shift (Opening & Closing)
              KeyedSubtree(
                key: _shiftHistoryKey,
                child: _ShiftHistoryCard(
                  shifts: allShifts,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ShiftHistoryCard extends StatelessWidget {
  const _ShiftHistoryCard({required this.shifts});

  final List<CashierShift> shifts;

  @override
  Widget build(BuildContext context) {
    final isCompact = isCompactMobileContext(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              isCompact ? 14 : 20,
              14,
              isCompact ? 14 : 20,
              12,
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Riwayat Shift Kasir (Opening & Closing)',
                      style: AppTextStyles.h3,
                    ),
                    StatusPill(
                      label: '${shifts.length} shift',
                      tone: StatusTone.neutral,
                      tabular: true,
                    ),
                  ],
                ),
                Text(
                  'Ketuk baris untuk Z-Report lengkap',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          if (shifts.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Center(
                child: Text(
                  'Belum ada riwayat Opening / Closing shift.',
                  style: AppTextStyles.caption,
                ),
              ),
            )
          else if (isCompact)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                children: [
                  for (var i = 0; i < shifts.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Builder(
                      builder: (_) {
                        final s = shifts[i];
                        final isOpen = s.status == 'open';
                        final diff = s.cashDifference ?? 0;
                        return Material(
                          color: AppColors.surfaceHover,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            onTap: () => showShiftSummaryDialog(context, s),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${s.openedByName} · ${formatTanggalWaktuId(s.openedAt)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.bodySemiBold
                                              .copyWith(fontSize: 12.5),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatusPill(
                                        label: isOpen ? 'Aktif' : 'Selesai',
                                        tone: isOpen
                                            ? StatusTone.accent
                                            : StatusTone.success,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        'Modal: ${formatRupiah(s.openingCash)}',
                                        style: AppTextStyles.numericCaption,
                                      ),
                                      if (!isOpen)
                                        StatusPill(
                                          label: diff == 0
                                              ? 'Pas (Rp 0)'
                                              : diff > 0
                                                  ? '+${formatRupiah(diff)}'
                                                  : '-${formatRupiah(diff.abs())}',
                                          tone: diff == 0
                                              ? StatusTone.success
                                              : diff > 0
                                                  ? StatusTone.info
                                                  : StatusTone.danger,
                                          tabular: true,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: constraints.maxWidth,
                    ),
                    child: DataTable(
                      showCheckboxColumn: false,
                      columnSpacing: 24,
                      horizontalMargin: 20,
                      headingRowColor: const WidgetStatePropertyAll(
                        AppColors.surfaceHover,
                      ),
                      columns: const [
                        DataColumn(label: Text('Buka Shift')),
                        DataColumn(label: Text('Kasir')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Modal Awal'), numeric: true),
                        DataColumn(label: Text('Kas Seharusnya'), numeric: true),
                        DataColumn(label: Text('Kas Aktual'), numeric: true),
                        DataColumn(label: Text('Selisih'), numeric: true),
                      ],
                      rows: [
                        for (final s in shifts)
                          DataRow(
                            onSelectChanged: (_) =>
                                showShiftSummaryDialog(context, s),
                            cells: [
                              DataCell(
                                Text(
                                  formatTanggalWaktuId(s.openedAt),
                                  style: AppTextStyles.numericCaption,
                                ),
                              ),
                              DataCell(
                                Text(
                                  s.openedByName,
                                  style: AppTextStyles.bodySemiBold,
                                ),
                              ),
                              DataCell(
                                StatusPill(
                                  label: s.status == 'open' ? 'Aktif' : 'Selesai',
                                  tone: s.status == 'open'
                                      ? StatusTone.accent
                                      : StatusTone.success,
                                ),
                              ),
                              DataCell(
                                Text(
                                  formatRupiah(s.openingCash),
                                  style: AppTextStyles.numericBody,
                                ),
                              ),
                              DataCell(
                                Text(
                                  s.status == 'closed'
                                      ? formatRupiah(s.expectedCash)
                                      : '-',
                                  style: AppTextStyles.numericBody,
                                ),
                              ),
                              DataCell(
                                Text(
                                  s.actualCash != null
                                      ? formatRupiah(s.actualCash!)
                                      : '-',
                                  style: AppTextStyles.numericBody,
                                ),
                              ),
                              DataCell(_buildDiffPill(s)),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildDiffPill(CashierShift s) {
    if (s.status != 'closed' || s.cashDifference == null) {
      return Text('-', style: AppTextStyles.caption);
    }
    final diff = s.cashDifference!;
    if (diff == 0) {
      return const StatusPill(
        label: 'Pas (Rp 0)',
        tone: StatusTone.success,
        tabular: true,
      );
    }
    if (diff > 0) {
      return StatusPill(
        label: '+${formatRupiah(diff)}',
        tone: StatusTone.info,
        tabular: true,
      );
    }
    return StatusPill(
      label: '-${formatRupiah(diff.abs())}',
      tone: StatusTone.danger,
      tabular: true,
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final FaIconData? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandPrimary : AppColors.surface,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? AppColors.brandPrimary : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                FaIcon(
                  icon,
                  size: 12,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTextStyles.captionMedium.copyWith(
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.amount,
    required this.subtitle,
    required this.color,
    required this.bgTint,
  });

  final String title;
  final int amount;
  final String subtitle;
  final Color color;
  final Color bgTint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: bgTint,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              title,
              style: AppTextStyles.label.copyWith(color: color),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            formatRupiah(amount),
            style: AppTextStyles.priceLarge.copyWith(color: color),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: AppTextStyles.caption),
        ],
      ),
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({
    required this.title,
    required this.firstLabel,
    required this.firstAmount,
    required this.firstPercent,
    required this.firstCount,
    required this.firstColor,
    required this.secondLabel,
    required this.secondAmount,
    required this.secondPercent,
    required this.secondCount,
    required this.secondColor,
  });

  final String title;
  final String firstLabel;
  final int firstAmount;
  final int firstPercent;
  final int firstCount;
  final Color firstColor;
  final String secondLabel;
  final int secondAmount;
  final int secondPercent;
  final int secondCount;
  final Color secondColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.h3),
          const SizedBox(height: 14),
          _BreakdownRow(
            label: '$firstLabel ($firstCount)',
            amount: firstAmount,
            percent: firstPercent,
            color: firstColor,
          ),
          const SizedBox(height: 12),
          _BreakdownRow(
            label: '$secondLabel ($secondCount)',
            amount: secondAmount,
            percent: secondPercent,
            color: secondColor,
          ),
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.amount,
    required this.percent,
    required this.color,
  });

  final String label;
  final int amount;
  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '${formatRupiah(amount)} ($percent%)',
                  style: AppTextStyles.priceSmall.copyWith(color: color),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            minHeight: 8,
            value: (percent / 100).clamp(0.0, 1.0),
            backgroundColor: AppColors.surfaceSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _CashDrawerReconciliationCard extends StatelessWidget {
  const _CashDrawerReconciliationCard({
    required this.shifts,
    required this.onViewHistory,
  });

  final List<CashierShift> shifts;
  final VoidCallback onViewHistory;

  @override
  Widget build(BuildContext context) {
    final closedShifts = shifts.where((s) => s.status == 'closed').toList();
    final totalExpected =
        closedShifts.fold<int>(0, (sum, s) => sum + s.expectedCash);
    final totalActual =
        closedShifts.fold<int>(0, (sum, s) => sum + (s.actualCash ?? 0));
    final totalDiff = closedShifts.fold<int>(
      0,
      (sum, s) => sum + (s.cashDifference ?? 0),
    );
    final isCompact = isCompactMobileContext(context);

    final StatusTone diffTone = closedShifts.isEmpty
        ? StatusTone.neutral
        : totalDiff == 0
            ? StatusTone.success
            : totalDiff > 0
                ? StatusTone.info
                : StatusTone.danger;
    final String diffBadge = closedShifts.isEmpty
        ? 'Belum Ada Tutup Shift'
        : totalDiff == 0
            ? 'Setoran Pas (Rp 0)'
            : totalDiff > 0
                ? 'Lebih +${formatRupiah(totalDiff)}'
                : 'Kurang -${formatRupiah(totalDiff.abs())}';

    return Container(
      padding: EdgeInsets.all(isCompact ? 14 : 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.brandAccentSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const FaIcon(
                      FontAwesomeIcons.cashRegister,
                      size: 14,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Setoran & Laci Kasir',
                          style: AppTextStyles.h3,
                        ),
                        Text(
                          '${closedShifts.length} shift tutup pada periode ini',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusPill(label: diffBadge, tone: diffTone, tabular: true),
                  TextButton(
                    onPressed: onViewHistory,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Detail Shift'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (ctx, constraints) {
              final narrow = constraints.maxWidth < 520;
              Widget statBox(String label, String value, Color color) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: AppTextStyles.caption),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          value,
                          style: AppTextStyles.priceMedium.copyWith(
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              final box1 = statBox(
                'Uang Seharusnya (Sistem)',
                formatRupiah(totalExpected),
                AppColors.textPrimary,
              );
              final box2 = statBox(
                'Uang di Laci (Aktual)',
                formatRupiah(totalActual),
                AppColors.brandPrimary,
              );
              final box3 = statBox(
                'Selisih Setoran',
                closedShifts.isEmpty
                    ? 'Rp 0'
                    : totalDiff == 0
                        ? 'Rp 0 (Pas)'
                        : totalDiff > 0
                            ? '+${formatRupiah(totalDiff)}'
                            : '-${formatRupiah(totalDiff.abs())}',
                totalDiff == 0
                    ? AppColors.success
                    : totalDiff > 0
                        ? AppColors.info
                        : AppColors.danger,
              );

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    box1,
                    const SizedBox(height: 8),
                    box2,
                    const SizedBox(height: 8),
                    box3,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: box1),
                  const SizedBox(width: 10),
                  Expanded(child: box2),
                  const SizedBox(width: 10),
                  Expanded(child: box3),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
