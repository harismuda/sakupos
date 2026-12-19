import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/table_repository.dart';

const List<String> kDefaultTableAreas = [
  'Area Depan',
  'Area Tengah',
  'Dekat Jendela',
  'Area Keluarga',
  'Outdoor',
];

enum _CmsTableFilter { all, active, inactive }

class TablesPage extends ConsumerStatefulWidget {
  const TablesPage({super.key});

  @override
  ConsumerState<TablesPage> createState() => _TablesPageState();
}

class _TablesPageState extends ConsumerState<TablesPage> {
  int? _selectedTableId;
  bool _creatingNew = false;
  _CmsTableFilter _mobileFilter = _CmsTableFilter.all;
  String _mobileSearch = '';

  final _nameCtrl = TextEditingController();
  final _areaCtrl = TextEditingController(text: 'Area Depan');
  final _capacityCtrl = TextEditingController(text: '4');
  bool _isActive = true;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _areaCtrl.dispose();
    _capacityCtrl.dispose();
    super.dispose();
  }

  void _populateForm(DiningTable? table) {
    if (table == null) {
      _creatingNew = true;
      _selectedTableId = null;
      _nameCtrl.clear();
      _areaCtrl.text = 'Area Depan';
      _capacityCtrl.text = '4';
      _isActive = true;
    } else {
      _creatingNew = false;
      _selectedTableId = table.id;
      _nameCtrl.text = table.name;
      _areaCtrl.text = table.area;
      _capacityCtrl.text = '${table.capacity}';
      _isActive = table.isActive;
    }
  }

  Future<void> _saveTable() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showAppToast(
        context,
        message: 'Nomor / nama meja wajib diisi.',
        tone: AppToastTone.error,
      );
      return;
    }
    final capacity = int.tryParse(_capacityCtrl.text.trim()) ?? 4;
    setState(() => _saving = true);
    try {
      final repo = ref.read(tableRepositoryProvider);
      if (_creatingNew || _selectedTableId == null) {
        final created = await repo.createTable(
          name: name,
          area: _areaCtrl.text.trim(),
          capacity: capacity,
          isActive: _isActive,
        );
        if (mounted) {
          setState(() => _populateForm(created));
          showAppToast(
            context,
            message: 'Meja "${created.name}" ditambahkan.',
            tone: AppToastTone.success,
          );
        }
      } else {
        final updated = await repo.updateTable(
          id: _selectedTableId!,
          name: name,
          area: _areaCtrl.text.trim(),
          capacity: capacity,
          isActive: _isActive,
        );
        if (mounted) {
          setState(() => _populateForm(updated));
          showAppToast(
            context,
            message: 'Meja "${updated.name}" diperbarui.',
            tone: AppToastTone.success,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          message: e.toString(),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteTable(DiningTable table) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hapus "${table.name}"?',
      message: 'Meja ini akan dihapus dari daftar layanan Dine In.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(tableRepositoryProvider).deleteTable(table.id);
      if (mounted) {
        if (_selectedTableId == table.id) {
          setState(() => _populateForm(null));
        }
        showAppToast(
          context,
          message: 'Meja "${table.name}" dihapus.',
          tone: AppToastTone.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          message: e.toString(),
          tone: AppToastTone.error,
        );
      }
    }
  }

  Future<void> _openMobileEditor(DiningTable? table) async {
    setState(() => _populateForm(table));
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Dialog(
            insetPadding: const EdgeInsets.all(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: _buildEditorForm(
                  onStateChanged: () => setModalState(() {}),
                  onSaved: () => Navigator.of(ctx).pop(),
                  isDialog: true,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEditorForm({
    VoidCallback? onStateChanged,
    VoidCallback? onSaved,
    bool isDialog = false,
  }) {
    final title = _creatingNew || _selectedTableId == null
        ? (AppStrings.of(context).isEn ? 'Add New Table' : 'Tambah Meja Baru')
        : 'Edit Meja';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: AppTextStyles.h2)),
            if (isDialog)
              IconButton(
                icon: const FaIcon(FontAwesomeIcons.xmark, size: 16),
                onPressed: () => Navigator.of(context).pop(),
              ),
          ],
        ),
        const Divider(height: 20),
        TextField(
          controller: _nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Nomor / Nama Meja',
            hintText: 'Contoh: Meja 01, VIP 1, Bar 02',
          ),
        ),
        const SizedBox(height: 14),
        Text('Area Layanan', style: AppTextStyles.captionMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kDefaultTableAreas.map((area) {
            final selected = _areaCtrl.text.trim() == area;
            return Material(
              color: selected ? AppColors.brandPrimary : AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() => _areaCtrl.text = area);
                  onStateChanged?.call();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    area,
                    style: AppTextStyles.captionMedium.copyWith(
                      color: selected ? Colors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _areaCtrl,
          decoration: const InputDecoration(
            labelText: 'Atau tulis area kustom',
            hintText: 'Misal: Lantai 2, Teras...',
          ),
          onChanged: (_) {
            setState(() {});
            onStateChanged?.call();
          },
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _capacityCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Kapasitas Kursi',
            suffixText: 'kursi',
          ),
        ),
        const SizedBox(height: 12),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              AppStrings.of(context).isEn
                  ? 'Active Table Status'
                  : 'Status Meja Aktif',
              style: AppTextStyles.bodySemiBold,
            ),
            subtitle: Text(
              AppStrings.of(context).isEn
                  ? 'Inactive tables are hidden on the cashier screen.'
                  : 'Meja nonaktif tidak muncul di kasir.',
              style: AppTextStyles.caption,
            ),
            value: _isActive,
            onChanged: (v) {
              setState(() => _isActive = v);
              onStateChanged?.call();
            },
          ),
        ),
        const SizedBox(height: 16),
        TouchButton(
          label: AppStrings.of(context).isEn ? 'Save Table' : 'Simpan Meja',
          icon: FontAwesomeIcons.check,
          variant: TouchButtonVariant.accent,
          expanded: true,
          loading: _saving,
          onPressed: () async {
            await _saveTable();
            if (!_saving && onSaved != null && mounted) {
              onSaved();
            }
          },
        ),
      ],
    );
  }

  String _badgeFor(String name) {
    final digits = RegExp(r'\d+').firstMatch(name)?.group(0);
    if (digits != null && digits.isNotEmpty) {
      return digits.length == 1 ? '0$digits' : digits;
    }
    final c = name.trim().toUpperCase();
    return c.length >= 2 ? c.substring(0, 2) : (c.isEmpty ? '--' : c);
  }

  Widget _mobileFilterPill(String label, _CmsTableFilter target) {
    final selected = _mobileFilter == target;
    return Material(
      color: selected ? AppColors.brandPrimary : AppColors.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: () => setState(() => _mobileFilter = target),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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

  @override
  Widget build(BuildContext context) {
    final tablesAsync = ref.watch(allTablesProvider);
    final isCompact = isCompactMobileContext(context);

    return tablesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Gagal memuat meja: $e')),
      data: (tables) {
        if (!isCompact &&
            !_creatingNew &&
            _selectedTableId == null &&
            tables.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_creatingNew && _selectedTableId == null) {
              setState(() => _populateForm(tables.first));
            }
          });
        }

        final activeCount = tables.where((t) => t.isActive).length;
        final inactiveCount = tables.length - activeCount;
        final q = _mobileSearch.trim().toLowerCase();
        final mobileFiltered = tables.where((t) {
          if (_mobileFilter == _CmsTableFilter.active && !t.isActive) {
            return false;
          }
          if (_mobileFilter == _CmsTableFilter.inactive && t.isActive) {
            return false;
          }
          if (q.isNotEmpty) {
            return t.name.toLowerCase().contains(q) ||
                t.area.toLowerCase().contains(q);
          }
          return true;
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
                            ? 'Table Management'
                            : 'Manajemen Meja',
                        style: AppTextStyles.h1,
                      ),
                      if (!isCompact)
                        Text(
                          'Atur daftar meja, kapasitas kursi, dan area layanan Dine In.',
                          style: AppTextStyles.caption,
                        ),
                    ],
                  ),
                  TouchButton(
                    label: isCompact
                        ? AppStrings.of(context).cmsTables
                        : (AppStrings.of(context).isEn
                            ? 'Add Table'
                            : 'Tambah Meja'),
                    icon: FontAwesomeIcons.plus,
                    variant: TouchButtonVariant.accent,
                    onPressed: () {
                      if (isCompact) {
                        _openMobileEditor(null);
                      } else {
                        setState(() => _populateForm(null));
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (isCompact) ...[
                // Mobile Search + Filter Pills (matches Penpot M18)
                TextField(
                  onChanged: (v) => setState(() => _mobileSearch = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari nomor meja atau area...',
                    prefixIcon: Icon(Icons.search, size: 18),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _mobileFilterPill(
                      'Semua (${tables.length})',
                      _CmsTableFilter.all,
                    ),
                    _mobileFilterPill(
                      'Aktif ($activeCount)',
                      _CmsTableFilter.active,
                    ),
                    _mobileFilterPill(
                      'Nonaktif ($inactiveCount)',
                      _CmsTableFilter.inactive,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (mobileFiltered.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Center(
                      child: Text(
                        'Tidak ada meja yang cocok.',
                        style: AppTextStyles.caption,
                      ),
                    ),
                  )
                else
                  ...mobileFiltered.map((t) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.name,
                                      style: AppTextStyles.bodySemiBold,
                                    ),
                                    Text(
                                      t.area,
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                              ),
                              StatusPill(
                                label: t.isActive ? 'Aktif' : 'Nonaktif',
                                tone: t.isActive
                                    ? StatusTone.success
                                    : StatusTone.accent,
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${t.capacity} Kursi · ${t.isActive ? 'Tampil di kasir' : 'Disembunyikan'}',
                                  style: AppTextStyles.caption,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hapus Meja',
                                icon: const FaIcon(
                                  FontAwesomeIcons.trashCan,
                                  size: 14,
                                  color: AppColors.danger,
                                ),
                                onPressed: () => _deleteTable(t),
                              ),
                              Material(
                                color: AppColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(8),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => _openMobileEditor(t),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    child: Text(
                                      'Edit',
                                      style: AppTextStyles.captionMedium
                                          .copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
              ] else
                // Tablet/Desktop Split View (matches Penpot CMS 09)
                LayoutBuilder(
                  builder: (ctx, constraints) {
                    final showSplit = constraints.maxWidth >= 780;
                    final listCard = Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: AppColors.border),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Text(
                                    'MEJA & AREA',
                                    style: AppTextStyles.captionMedium.copyWith(
                                      fontSize: 11,
                                      letterSpacing: 0.5,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    'KAPASITAS',
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.captionMedium.copyWith(
                                      fontSize: 11,
                                      letterSpacing: 0.5,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    'STATUS',
                                    textAlign: TextAlign.right,
                                    style: AppTextStyles.captionMedium.copyWith(
                                      fontSize: 11,
                                      letterSpacing: 0.5,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (tables.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(32),
                              child: Center(
                                child: Text(
                                  'Belum ada meja terdaftar.',
                                  style: AppTextStyles.caption,
                                ),
                              ),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(10),
                              itemCount: tables.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (_, idx) {
                                final t = tables[idx];
                                final selected =
                                    showSplit && _selectedTableId == t.id;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    if (!showSplit) {
                                      _openMobileEditor(t);
                                    } else {
                                      setState(() => _populateForm(t));
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppColors.brandAccentSoft
                                              .withValues(alpha: 0.45)
                                          : AppColors.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: selected
                                            ? AppColors.brandAccent
                                            : Colors.transparent,
                                        width: 1.4,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 5,
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 40,
                                                height: 40,
                                                decoration: BoxDecoration(
                                                  color: selected
                                                      ? AppColors.brandAccent
                                                      : AppColors.surfaceSubtle,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  _badgeFor(t.name),
                                                  style: AppTextStyles
                                                      .bodySemiBold
                                                      .copyWith(
                                                    color: selected
                                                        ? Colors.white
                                                        : AppColors.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      t.name,
                                                      style: AppTextStyles
                                                          .bodySemiBold,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    Text(
                                                      t.area,
                                                      style:
                                                          AppTextStyles.caption,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            '${t.capacity} Kursi',
                                            textAlign: TextAlign.center,
                                            style: AppTextStyles.bodySemiBold,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              StatusPill(
                                                label: t.isActive
                                                    ? 'Aktif'
                                                    : 'Nonaktif',
                                                tone: t.isActive
                                                    ? StatusTone.success
                                                    : StatusTone.neutral,
                                              ),
                                              IconButton(
                                                tooltip: 'Hapus Meja',
                                                icon: const FaIcon(
                                                  FontAwesomeIcons.trashCan,
                                                  size: 13,
                                                  color: AppColors.danger,
                                                ),
                                                onPressed: () =>
                                                    _deleteTable(t),
                                              ),
                                            ],
                                          ),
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

                    if (!showSplit) return listCard;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: listCard),
                        const SizedBox(width: 18),
                        Expanded(
                          flex: 4,
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: _buildEditorForm(),
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
