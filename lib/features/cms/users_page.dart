import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/auth_repository.dart';

final _allUsersProvider = StreamProvider<List<User>>((ref) {
  return ref.watch(authRepositoryProvider).watchAllUsers();
});

class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    showAppToast(
      context,
      message: message,
      tone: isError ? AppToastTone.error : AppToastTone.success,
    );
  }

  Future<void> _openUserEditor({User? existing}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UserEditorDialog(existing: existing),
    );
  }

  Future<void> _toggleUserActive(User user, bool nextActive) async {
    try {
      await ref
          .read(authRepositoryProvider)
          .toggleUserActive(user.id, nextActive);
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(_allUsersProvider).value ?? const [];

    final isCompact = isCompactMobileContext(context);

    return SingleChildScrollView(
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
                  Text(AppStrings.of(context).cmsUsers,
                      style: AppTextStyles.h1),
                  const SizedBox(height: 2),
                  Text(
                    'Kelola akun kasir (Staff) dan System Administrator. Setiap akun aktif wajib memiliki PIN 6 digit unik.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              TouchButton(
                label: AppStrings.of(context).isEn
                    ? 'Add User'
                    : 'Tambah User',
                icon: FontAwesomeIcons.plus,
                variant: TouchButtonVariant.accent,
                onPressed: () => _openUserEditor(),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Persistent PIN Lockout Security Banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.infoSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.info.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const FaIcon(
                  FontAwesomeIcons.shieldHalved,
                  size: 15,
                  color: AppColors.info,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Proteksi PIN 6 Digit Persisten',
                        style: AppTextStyles.captionMedium.copyWith(
                          color: AppColors.info,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '5x salah PIN otomatis terkunci 30 detik (Login & Void Admin).',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.info,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (isCompact)
            Column(
              children: [
                for (var i = 0; i < users.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Builder(
                    builder: (_) {
                      final u = users[i];
                      final isAdmin = u.role == 'admin';
                      final initial = u.name.trim().isEmpty
                          ? '?'
                          : u.name.trim()[0].toUpperCase();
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
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: isAdmin
                                        ? AppColors.brandAccentSoft
                                        : AppColors.surfaceSubtle,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    initial,
                                    style: AppTextStyles.bodySemiBold.copyWith(
                                      color: isAdmin
                                          ? AppColors.brandAccent
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        u.name,
                                        style: AppTextStyles.bodySemiBold,
                                      ),
                                      Text(
                                        isAdmin ? 'System Admin' : 'Staff',
                                        style: AppTextStyles.caption.copyWith(
                                          color: isAdmin
                                              ? AppColors.brandAccent
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: u.isActive,
                                  onChanged: (v) => _toggleUserActive(u, v),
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
                                  label: u.isActive ? 'Aktif' : 'Nonaktif',
                                  tone: u.isActive
                                      ? StatusTone.success
                                      : StatusTone.neutral,
                                ),
                                TouchButton(
                                  label: 'Edit & PIN',
                                  icon: FontAwesomeIcons.pen,
                                  variant: TouchButtonVariant.outline,
                                  minHeight: 36,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  onPressed: () => _openUserEditor(existing: u),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            )
          else
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: LayoutBuilder(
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
                      headingRowColor: const WidgetStatePropertyAll(
                        AppColors.surfaceHover,
                      ),
                      columns: const [
                        DataColumn(label: Text('Nama Lengkap')),
                        DataColumn(label: Text('Role')),
                        DataColumn(label: Text('PIN')),
                        DataColumn(label: Text('Status Aktif')),
                        DataColumn(label: Text('Aksi')),
                      ],
                      rows: [
                        for (final u in users)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(u.name, style: AppTextStyles.bodySemiBold),
                              ),
                              DataCell(
                                StatusPill(
                                  label: u.role == 'admin'
                                      ? 'System Admin'
                                      : 'Staff',
                                  tone: u.role == 'admin'
                                      ? StatusTone.accent
                                      : StatusTone.neutral,
                                ),
                              ),
                              DataCell(
                                Text(
                                  '••••••',
                                  style: AppTextStyles.bodySemiBold.copyWith(
                                    letterSpacing: 3,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(
                                Switch(
                                  value: u.isActive,
                                  onChanged: (v) => _toggleUserActive(u, v),
                                ),
                              ),
                              DataCell(
                                TouchButton(
                                  label: 'Edit / Reset PIN',
                                  icon: FontAwesomeIcons.pen,
                                  variant: TouchButtonVariant.outline,
                                  minHeight: 38,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  onPressed: () => _openUserEditor(existing: u),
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
          ),
        ],
      ),
    );
  }
}

class _UserEditorDialog extends ConsumerStatefulWidget {
  const _UserEditorDialog({this.existing});

  final User? existing;

  @override
  ConsumerState<_UserEditorDialog> createState() => _UserEditorDialogState();
}

class _UserEditorDialogState extends ConsumerState<_UserEditorDialog> {
  late final TextEditingController _nameCtrl;
  final TextEditingController _pinCtrl = TextEditingController();
  late String _role;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _role = e?.role ?? 'staff';
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      if (widget.existing == null) {
        await repo.createUser(
          name: _nameCtrl.text,
          role: _role,
          pin: _pinCtrl.text.trim(),
          isActive: _isActive,
        );
      } else {
        await repo.updateUser(
          id: widget.existing!.id,
          name: _nameCtrl.text,
          role: _role,
          newPin: _pinCtrl.text.trim().isEmpty ? null : _pinCtrl.text.trim(),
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
    final isEdit = widget.existing != null;
    final compact = isCompactMobileContext(context);

    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isEdit
                    ? (AppStrings.of(context).isEn
                        ? 'Edit User & Reset PIN'
                        : 'Edit User & Reset PIN')
                    : (AppStrings.of(context).isEn
                        ? 'Add New User'
                        : 'Tambah User Baru'),
                style: AppTextStyles.h2,
              ),
              const SizedBox(height: 16),
              Text('Nama Lengkap', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(hintText: 'Contoh: Budi'),
              ),
              const SizedBox(height: 14),
              Text('Role Hak Akses', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TouchButton(
                      label: 'Staff (Kasir)',
                      variant: _role == 'staff'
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
                      onPressed: () => setState(() => _role = 'staff'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TouchButton(
                      label: 'System Admin',
                      variant: _role == 'admin'
                          ? TouchButtonVariant.accent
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
                      onPressed: () => setState(() => _role = 'admin'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                isEdit
                    ? 'PIN Baru (6 Digit - kosongkan jika tidak diubah)'
                    : 'PIN 6 Digit',
                style: AppTextStyles.captionMedium,
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _pinCtrl,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AppTextStyles.numericBody.copyWith(letterSpacing: 4),
                decoration: const InputDecoration(
                  hintText: '••••••',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Akun Aktif', style: AppTextStyles.bodySemiBold),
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
              const SizedBox(height: 20),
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
