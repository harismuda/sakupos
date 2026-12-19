import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/discount_repository.dart';

final _allDiscountsProvider = StreamProvider<List<Discount>>((ref) {
  return ref.watch(discountRepositoryProvider).watchAllDiscounts();
});

class DiscountsPage extends ConsumerWidget {
  const DiscountsPage({super.key});

  Future<void> _openEditor(BuildContext context, {Discount? existing}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DiscountEditorDialog(existing: existing),
    );
  }

  Future<void> _deleteDiscount(
    BuildContext context,
    WidgetRef ref,
    Discount discount,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hapus Diskon "${discount.name}"?',
      message: 'Aturan diskon ini akan dihapus secara permanen.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(discountRepositoryProvider).deleteDiscount(discount.id);
    } catch (e) {
      if (context.mounted) {
        showAppToast(
          context,
          message: e.toString(),
          tone: AppToastTone.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discounts = ref.watch(_allDiscountsProvider).value ?? const [];

    final isCompact = isCompactMobileContext(context);

    return Padding(
      padding: EdgeInsets.all(isCompact ? 14 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                        ? 'Discount Rules'
                        : 'Aturan Diskon',
                    style: AppTextStyles.h1,
                  ),
                  Text(
                    'Atur preset diskon Persentase (%) atau Nominal (Rp) beserta izin akses Staff.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              TouchButton(
                label: AppStrings.of(context).isEn
                    ? 'Add Discount'
                    : 'Tambah Diskon',
                icon: FontAwesomeIcons.plus,
                variant: TouchButtonVariant.accent,
                onPressed: () => _openEditor(context),
              ),
            ],
          ),
          SizedBox(height: isCompact ? 12 : 18),
          Expanded(
            child: discounts.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Center(
                      child: Text(
                        'Belum ada aturan diskon.',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  )
                : isCompact
                    ? ListView.separated(
                        itemCount: discounts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final d = discounts[idx];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d.name,
                                            style: AppTextStyles.bodySemiBold,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Potongan ${d.type == 'percent' ? '${d.value}%' : formatRupiah(d.value)}',
                                            style: AppTextStyles.captionMedium
                                                .copyWith(
                                              color: AppColors.success,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: d.isActive,
                                      onChanged: (val) async {
                                        await ref
                                            .read(discountRepositoryProvider)
                                            .toggleDiscountActive(d.id, val);
                                      },
                                    ),
                                  ],
                                ),
                                const Divider(height: 14),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    StatusPill(
                                      label: d.allowStaff
                                          ? 'Staff & Admin'
                                          : 'Admin Saja',
                                      tone: d.allowStaff
                                          ? StatusTone.success
                                          : StatusTone.warning,
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TouchButton(
                                          label: 'Edit',
                                          icon: FontAwesomeIcons.pen,
                                          variant: TouchButtonVariant.outline,
                                          minHeight: 36,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          onPressed: () => _openEditor(
                                            context,
                                            existing: d,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        TouchButton(
                                          label: 'Hapus',
                                          icon: FontAwesomeIcons.trash,
                                          variant: TouchButtonVariant.danger,
                                          minHeight: 36,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          onPressed: () => _deleteDiscount(
                                            context,
                                            ref,
                                            d,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      )
                    : Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return SingleChildScrollView(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minWidth: constraints.maxWidth,
                                  ),
                                  child: DataTable(
                                    columnSpacing: 28,
                                    horizontalMargin: 20,
                            headingRowColor: const WidgetStatePropertyAll(
                              AppColors.surfaceHover,
                            ),
                            dataRowMinHeight: 56,
                            dataRowMaxHeight: 64,
                            columns: const [
                              DataColumn(label: Text('Nama Aturan')),
                              DataColumn(label: Text('Tipe')),
                              DataColumn(label: Text('Nilai'), numeric: true),
                              DataColumn(label: Text('Izin Akses')),
                              DataColumn(label: Text('Aktif')),
                              DataColumn(label: Text('Aksi')),
                            ],
                            rows: [
                              for (final d in discounts)
                                DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        d.name,
                                        style: AppTextStyles.bodySemiBold,
                                      ),
                                    ),
                                    DataCell(
                                      d.type == 'percent'
                                          ? const StatusPill(
                                              label: 'Persentase %',
                                              tone: StatusTone.info,
                                              icon: FontAwesomeIcons.percent,
                                            )
                                          : const StatusPill(
                                              label: 'Nominal Rp',
                                              tone: StatusTone.accent,
                                              icon: FontAwesomeIcons.tag,
                                            ),
                                    ),
                                    DataCell(
                                      Text(
                                        d.type == 'percent'
                                            ? '${d.value}%'
                                            : formatRupiah(d.value),
                                        style: AppTextStyles.priceSmall,
                                      ),
                                    ),
                                    DataCell(
                                      StatusPill(
                                        label: d.allowStaff
                                            ? 'Staff & Admin'
                                            : 'Admin Saja',
                                        tone: d.allowStaff
                                            ? StatusTone.success
                                            : StatusTone.warning,
                                      ),
                                    ),
                                    DataCell(
                                      Switch(
                                        value: d.isActive,
                                        onChanged: (val) async {
                                          await ref
                                              .read(discountRepositoryProvider)
                                              .toggleDiscountActive(d.id, val);
                                        },
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TouchButton(
                                            label: 'Edit',
                                            icon: FontAwesomeIcons.pen,
                                            variant: TouchButtonVariant.outline,
                                            minHeight: 38,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            onPressed: () => _openEditor(
                                              context,
                                              existing: d,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          IconButton(
                                            tooltip: 'Hapus',
                                            icon: const FaIcon(
                                              FontAwesomeIcons.trash,
                                              size: 14,
                                              color: AppColors.danger,
                                            ),
                                            onPressed: () =>
                                                _deleteDiscount(context, ref, d),
                                          ),
                                        ],
                                      ),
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
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscountEditorDialog extends ConsumerStatefulWidget {
  const _DiscountEditorDialog({this.existing});

  final Discount? existing;

  @override
  ConsumerState<_DiscountEditorDialog> createState() =>
      _DiscountEditorDialogState();
}

class _DiscountEditorDialogState extends ConsumerState<_DiscountEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _valueCtrl;
  late String _type;
  late bool _allowStaff;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _valueCtrl = TextEditingController(text: e != null ? '${e.value}' : '');
    _type = e?.type ?? 'percent';
    _allowStaff = e?.allowStaff ?? true;
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(discountRepositoryProvider);
      final value = parseRupiahInput(_valueCtrl.text);
      if (widget.existing == null) {
        await repo.createDiscount(
          name: _nameCtrl.text,
          type: _type,
          value: value,
          allowStaff: _allowStaff,
          isActive: _isActive,
        );
      } else {
        await repo.updateDiscount(
          id: widget.existing!.id,
          name: _nameCtrl.text,
          type: _type,
          value: value,
          allowStaff: _allowStaff,
          isActive: _isActive,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = isCompactMobileContext(context);

    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null
                    ? 'Tambah Aturan Diskon'
                    : 'Edit Aturan Diskon',
                style: AppTextStyles.h2,
              ),
              const SizedBox(height: 16),
              Text('Nama Diskon', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Promo Pagi',
                ),
              ),
              const SizedBox(height: 14),
              Text('Tipe Diskon', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TouchButton(
                      label: compact ? 'Persen (%)' : 'Persentase (%)',
                      icon: FontAwesomeIcons.percent,
                      variant: _type == 'percent'
                          ? TouchButtonVariant.primary
                          : TouchButtonVariant.outline,
                      expanded: true,
                      padding: compact
                          ? const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            )
                          : const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                      onPressed: () => setState(() => _type = 'percent'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TouchButton(
                      label: 'Nominal (Rp)',
                      icon: FontAwesomeIcons.tag,
                      variant: _type == 'fixed'
                          ? TouchButtonVariant.primary
                          : TouchButtonVariant.outline,
                      expanded: true,
                      padding: compact
                          ? const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            )
                          : const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                      onPressed: () => setState(() => _type = 'fixed'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                _type == 'percent' ? 'Nilai Persentase (1 - 100)' : 'Nominal (Rp)',
                style: AppTextStyles.captionMedium,
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _valueCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AppTextStyles.numericBody,
                decoration: InputDecoration(
                  hintText: _type == 'percent' ? '10' : '5000',
                ),
              ),
              const SizedBox(height: 14),
              Text('Izin Akses Kasir', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TouchButton(
                      label: 'Staff & Admin',
                      variant: _allowStaff
                          ? TouchButtonVariant.success
                          : TouchButtonVariant.outline,
                      expanded: true,
                      padding: compact
                          ? const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            )
                          : const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                      onPressed: () => setState(() => _allowStaff = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TouchButton(
                      label: 'Admin Saja',
                      variant: !_allowStaff
                          ? TouchButtonVariant.primary
                          : TouchButtonVariant.outline,
                      expanded: true,
                      padding: compact
                          ? const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            )
                          : const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                      onPressed: () => setState(() => _allowStaff = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Status Aktif', style: AppTextStyles.bodySemiBold),
                  Switch(
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: AppTextStyles.captionMedium.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (compact)
                Row(
                  children: [
                    Expanded(
                      child: TouchButton(
                        label: AppStrings.of(context).cancel,
                        variant: TouchButtonVariant.outline,
                        expanded: true,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TouchButton(
                        label: AppStrings.of(context).save,
                        icon: FontAwesomeIcons.check,
                        variant: TouchButtonVariant.accent,
                        expanded: true,
                        loading: _saving,
                        onPressed: _save,
                      ),
                    ),
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TouchButton(
                      label: AppStrings.of(context).cancel,
                      variant: TouchButtonVariant.outline,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    TouchButton(
                      label: AppStrings.of(context).save,
                      icon: FontAwesomeIcons.check,
                      variant: TouchButtonVariant.accent,
                      loading: _saving,
                      onPressed: _save,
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
