import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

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

class TablesPage extends ConsumerStatefulWidget {
  const TablesPage({super.key});

  @override
  ConsumerState<TablesPage> createState() => _TablesPageState();
}

class _TablesPageState extends ConsumerState<TablesPage> {
  int? _selectedTableId;
  bool _creatingNew = false;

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
        ? 'Tambah Meja Baru'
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
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: kDefaultTableAreas.map((area) {
            final selected = _areaCtrl.text.trim() == area;
            return ChoiceChip(
              label: Text(area),
              selected: selected,
              onSelected: (_) {
                setState(() => _areaCtrl.text = area);
                onStateChanged?.call();
              },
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
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Status Meja Aktif', style: AppTextStyles.bodySemiBold),
          subtitle: Text(
            'Meja nonaktif tidak muncul di kasir.',
            style: AppTextStyles.caption,
          ),
          value: _isActive,
          onChanged: (v) {
            setState(() => _isActive = v);
            onStateChanged?.call();
          },
        ),
        const SizedBox(height: 16),
        TouchButton(
          label: 'Simpan Meja',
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
                      Text('Manajemen Meja', style: AppTextStyles.h1),
                      Text(
                        'Atur daftar meja, kapasitas kursi, dan area layanan Dine In.',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                  TouchButton(
                    label: 'Tambah Meja',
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
              const SizedBox(height: 18),

              LayoutBuilder(
                builder: (ctx, constraints) {
                  final showSplit = !isCompact && constraints.maxWidth >= 780;
                  final listCard = Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: tables.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              children: [
                                const FaIcon(
                                  FontAwesomeIcons.chair,
                                  size: 28,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Belum ada meja terdaftar',
                                  style: AppTextStyles.bodySemiBold,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Tekan "Tambah Meja" untuk menambahkan meja Dine In.',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(12),
                            itemCount: tables.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final t = tables[idx];
                              final selected =
                                  showSplit && _selectedTableId == t.id;
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  if (isCompact || !showSplit) {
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
                                          : AppColors.border,
                                      width: selected ? 1.5 : 1,
                                    ),
                                  ),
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
                                          style: AppTextStyles.bodySemiBold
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
                                              style: AppTextStyles.bodySemiBold,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              '${t.area} • ${t.capacity} Kursi',
                                              style: AppTextStyles.caption,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatusPill(
                                        label:
                                            t.isActive ? 'Aktif' : 'Nonaktif',
                                        tone: t.isActive
                                            ? StatusTone.success
                                            : StatusTone.neutral,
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
                                    ],
                                  ),
                                ),
                              );
                            },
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
