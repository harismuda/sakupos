import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/apk_installer.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/esc_pos_builder.dart';
import '../../core/utils/issue_reporter.dart';
import '../../core/utils/platform_file.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/utils/thermal_printer.dart';
import '../../core/utils/update_checker.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/donation_modal.dart';
import '../../core/widgets/issue_report_modal.dart';
import '../../core/widgets/receipt_bill_view.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../core/widgets/update_banner.dart';
import '../../data/repositories/backup_repository.dart';
import '../auth/auth_controller.dart';
import '../pos/pos_controller.dart';

final _appSettingsProvider = StreamProvider<Map<String, String>>((ref) {
  return ref.watch(backupRepositoryProvider).watchSettings();
});

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _busyBackup = false;
  bool _busyRestore = false;

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    showAppToast(
      context,
      message: message,
      tone: isError ? AppToastTone.error : AppToastTone.success,
    );
  }

  Future<void> _openBrandModal() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _BrandSettingsDialog(),
    );
  }

  Future<void> _openBillTemplateModal() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _BillTemplateSettingsDialog(),
    );
  }

  Future<void> _openPrinterModal() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _PrinterSettingsDialog(),
    );
  }

  Future<void> _openQrisModal() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _QrisSettingsDialog(),
    );
  }

  Future<void> _openDisplayModeModal(DisplayModeOverride currentMode) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final compact = isCompactMobileContext(ctx);
        Widget optionTile({
          required DisplayModeOverride mode,
          required String title,
          required String subtitle,
        }) {
          final isActive = currentMode == mode;
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              Navigator.of(ctx).pop();
              await ref.read(backupRepositoryProvider).saveDisplayMode(mode);
              _showSnack('Mode tampilan diubah ke ${mode.label}.');
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isActive ? AppColors.brandPrimary : AppColors.border,
                  width: isActive ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: AppTextStyles.bodySemiBold),
                        const SizedBox(height: 2),
                        Text(subtitle, style: AppTextStyles.caption),
                      ],
                    ),
                  ),
                  if (isActive) ...[
                    const SizedBox(width: 8),
                    const StatusPill(
                      label: 'Aktif',
                      tone: StatusTone.success,
                    ),
                  ],
                ],
              ),
            ),
          );
        }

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
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.infoSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: const FaIcon(
                          FontAwesomeIcons.tabletScreenButton,
                          size: 16,
                          color: AppColors.info,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Mode Tampilan', style: AppTextStyles.h2),
                            Text(
                              'Pilih orientasi layar untuk perangkat ini.',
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
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  optionTile(
                    mode: DisplayModeOverride.auto,
                    title: 'Otomatis (Disarankan)',
                    subtitle: 'Menyesuaikan ukuran layar HP atau tablet secara otomatis.',
                  ),
                  const SizedBox(height: 10),
                  optionTile(
                    mode: DisplayModeOverride.phone,
                    title: 'Mode HP (Portrait)',
                    subtitle: 'Tampilan tegak khusus layar HP.',
                  ),
                  const SizedBox(height: 10),
                  optionTile(
                    mode: DisplayModeOverride.tablet,
                    title: 'Mode Tablet (Landscape)',
                    subtitle: 'Tampilan mendatar layar lebar untuk tablet (termasuk 8"-8.7").',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openLanguageModal() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final compact = isCompactMobileContext(ctx);
        return Dialog(
          insetPadding: compact
              ? const EdgeInsets.all(12)
              : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(compact ? 16 : 24),
              child: Consumer(
                builder: (ctx, dialogRef, _) {
                  final currentLocale =
                      dialogRef.watch(appLocaleProvider).value ?? AppLocale.id;
                  final s = AppStrings.fromLocale(currentLocale);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.infoSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: const FaIcon(
                              FontAwesomeIcons.globe,
                              size: 16,
                              color: AppColors.info,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.appLanguageTitle,
                                    style: AppTextStyles.h2),
                                Text(
                                  s.appLanguageSubtitle,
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
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Bahasa Indonesia
                      InkWell(
                        key: const Key('language_option_id'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => dialogRef
                            .read(backupRepositoryProvider)
                            .setAppLocale(AppLocale.id),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: currentLocale == AppLocale.id
                                ? AppColors.surface
                                : AppColors.surfaceHover,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: currentLocale == AppLocale.id
                                  ? AppColors.brandPrimary
                                  : AppColors.border,
                              width: currentLocale == AppLocale.id ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Bahasa Indonesia',
                                      style: AppTextStyles.bodySemiBold,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      s.indonesianDesc,
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (currentLocale == AppLocale.id)
                                StatusPill(
                                  label: s.active,
                                  tone: StatusTone.success,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // English
                      InkWell(
                        key: const Key('language_option_en'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => dialogRef
                            .read(backupRepositoryProvider)
                            .setAppLocale(AppLocale.en),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: currentLocale == AppLocale.en
                                ? AppColors.surface
                                : AppColors.surfaceHover,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: currentLocale == AppLocale.en
                                  ? AppColors.brandPrimary
                                  : AppColors.border,
                              width: currentLocale == AppLocale.en ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'English',
                                      style: AppTextStyles.bodySemiBold,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      s.englishDesc,
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (currentLocale == AppLocale.en)
                                StatusPill(
                                  label: s.active,
                                  tone: StatusTone.success,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TouchButton(
                            label: s.close,
                            variant: TouchButtonVariant.primary,
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _pinHomeShortcut(BrandSettings brand) async {
    try {
      final ok = await pinBrandHomeShortcut(
        label: brand.storeName,
        iconPath: brand.hasCustomLogo ? brand.logoPath : null,
      );
      if (ok) {
        _showSnack(
          'Permintaan shortcut "${brand.storeName}" dikirim. Konfirmasi pada dialog beranda Android.',
        );
      } else {
        _showSnack(
          'Launcher perangkat ini tidak mendukung pembuatan shortcut beranda otomatis.',
          isError: true,
        );
      }
    } catch (e) {
      _showSnack('Gagal membuat shortcut beranda: $e', isError: true);
    }
  }

  Future<void> _backupDatabase() async {
    if (_busyBackup) return;
    setState(() => _busyBackup = true);
    try {
      final savedPath =
          await ref.read(backupRepositoryProvider).createDatabaseBackup();
      _showSnack('Backup berhasil disimpan: $savedPath');
    } catch (e) {
      _showSnack('Gagal backup database: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _restoreDatabase() async {
    if (_busyRestore) return;
    if (!ref.read(backupRepositoryProvider).supportsSqliteFileBackup) {
      _showSnack(
        'Restore file .sqlite hanya tersedia pada versi tablet/desktop (Android & Windows).',
        isError: true,
      );
      return;
    }
    final picked = await FilePicker.pickFile(type: FileType.any);
    if (picked == null || !mounted) return;

    final confirmed = await showConfirmDialog(
      context,
      title: 'Restore Database Lokal?',
      message:
          'Seluruh data transaksi, menu, dan user saat ini akan digantikan oleh file "${picked.name}". Setelah selesai, sesi akan dikunci untuk memuat ulang data.',
      confirmLabel: 'Ya, Restore Sekarang',
      destructive: true,
    );
    if (!confirmed) return;

    setState(() => _busyRestore = true);
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        throw BackupException('Gagal membaca file backup.');
      }
      await ref.read(backupRepositoryProvider).restoreDatabaseFromBytes(bytes);
      ref.read(posControllerProvider.notifier).clearCart();
      ref.read(authControllerProvider.notifier).logout();
    } catch (e) {
      if (mounted) {
        setState(() => _busyRestore = false);
        _showSnack('Gagal restore database: $e', isError: true);
      }
    }
  }

  Future<void> _checkUpdates() async {
    final info = await ref
        .read(updateControllerProvider.notifier)
        .checkForUpdates(resetDismiss: true);
    if (!mounted) return;
    if (info != null) {
      await showAppUpdateDialog(context, info);
    } else {
      _showSnack(
        'Aplikasi sudah menggunakan versi terbaru (v${ref.read(updateControllerProvider).currentVersion}) atau perangkat sedang offline.',
      );
    }
  }

  Future<void> _openDonation() => showDonationModal(context);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);
    final printer = PrinterSettings.fromMap(settings);
    final displayMode = parseDisplayModeOverride(
      settings[kDisplayModeSettingKey],
    );
    final updateState = ref.watch(updateControllerProvider);
    final hasQrisFile = hasValidQrisImage(brand.qrisImagePath);
    final errCount = AppErrorLog.count;

    final isCompact = isCompactMobileContext(context);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isCompact ? 14 : 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(AppStrings.of(context).settingsTitle,
                  style: AppTextStyles.h1),
              const SizedBox(height: 4),
              Text(
                AppStrings.of(context).isEn
                    ? 'Manage store identity, QRIS payment, local backups, and app updates.'
                    : 'Kelola identitas toko, pembayaran QRIS, cadangan data, dan pembaruan aplikasi.',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: 24),

              // Group 1: Identitas & Tampilan Toko
              _SettingsSectionLabel(
                  title: AppStrings.of(context).settingsSectionBrand),
              const SizedBox(height: 8),
              _SettingsGroupCard(
                children: [
                  _SettingsActionTile(
                    leading: _BrandMiniPreview(brand: brand),
                    title: AppStrings.of(context).isEn
                        ? 'Store Identity & Branding'
                        : 'Identitas & Branding Aplikasi',
                    subtitle:
                        '${brand.storeName} • ${brand.storeTagline} • Prefix ${brand.invoicePrefix}',
                    actionLabel: AppStrings.of(context).setBrand,
                    actionIcon: FontAwesomeIcons.pen,
                    onPressed: _openBrandModal,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.receipt,
                    iconBg: AppColors.brandAccentSoft,
                    iconColor: AppColors.brandAccent,
                    title: AppStrings.of(context).billTemplateTitle,
                    subtitle: AppStrings.of(context).isEn
                        ? 'Format ${brand.billPaperWidth} • Logo ${brand.billShowLogo ? 'shown' : 'hidden'} • Auto-preview ${brand.billAutoPreview ? 'on' : 'off'}'
                        : 'Format ${brand.billPaperWidth} • Logo ${brand.billShowLogo ? 'tampil' : 'sembunyi'} (mengikuti logo brand) • Auto-preview ${brand.billAutoPreview ? 'aktif' : 'nonaktif'}',
                    badge: StatusPill(
                      label: brand.billPaperWidth,
                      tone: StatusTone.neutral,
                      tabular: true,
                    ),
                    actionLabel: AppStrings.of(context).isEn
                        ? 'Edit Bill'
                        : 'Atur Bill',
                    actionIcon: FontAwesomeIcons.receipt,
                    onPressed: _openBillTemplateModal,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.print,
                    iconBg: AppColors.brandAccentSoft,
                    iconColor: AppColors.brandAccent,
                    title: AppStrings.of(context).thermalPrinterTitle,
                    subtitle: printer.hasPrinter
                        ? '${printer.printerName} • Auto-print ${printer.autoPrint ? (AppStrings.of(context).isEn ? 'on' : 'aktif') : (AppStrings.of(context).isEn ? 'off' : 'nonaktif')}'
                        : (supportsBluetoothThermalPrinter
                            ? (AppStrings.of(context).isEn
                                ? 'No printer selected yet (Android Bluetooth / Windows USB & Bluetooth, 58mm / 80mm).'
                                : 'Belum ada printer dipilih (Bluetooth Android / USB & Bluetooth Windows, 58mm / 80mm).')
                            : (AppStrings.of(context).isEn
                                ? 'Direct printing is available on Android & Windows (falls back to Preview Bill / PNG on Web).'
                                : 'Cetak langsung tersedia di Android & Windows (fallback ke Preview Bill / PNG di Web).')),
                    badge: StatusPill(
                      label: printer.hasPrinter
                          ? (AppStrings.of(context).isEn
                              ? 'Connected'
                              : 'Terhubung')
                          : (AppStrings.of(context).isEn
                              ? 'Not Set'
                              : 'Belum Atur'),
                      tone: printer.hasPrinter
                          ? StatusTone.success
                          : StatusTone.neutral,
                    ),
                    actionLabel: AppStrings.of(context).setPrinter,
                    actionIcon: FontAwesomeIcons.print,
                    onPressed: _openPrinterModal,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.tabletScreenButton,
                    iconBg: AppColors.infoSoft,
                    iconColor: AppColors.info,
                    title: AppStrings.of(context).isEn
                        ? 'Display Mode'
                        : 'Mode Tampilan',
                    subtitle: switch (displayMode) {
                      DisplayModeOverride.auto => AppStrings.of(context).isEn
                          ? 'Automatically adapts to Phone (Portrait) or Tablet (Landscape).'
                          : 'Otomatis menyesuaikan layar HP (Portrait) atau Tablet (Landscape).',
                      DisplayModeOverride.phone => AppStrings.of(context).isEn
                          ? 'Forced to Phone Mode (Portrait).'
                          : 'Dipaksa menggunakan Mode HP (Portrait).',
                      DisplayModeOverride.tablet => AppStrings.of(context).isEn
                          ? 'Forced to Tablet Mode (Landscape).'
                          : 'Dipaksa menggunakan Mode Tablet (Landscape).',
                    },
                    badge: StatusPill(
                      label: AppStrings.of(context).isEn
                          ? switch (displayMode) {
                              DisplayModeOverride.auto => 'Auto',
                              DisplayModeOverride.phone => 'Phone',
                              DisplayModeOverride.tablet => 'Tablet',
                            }
                          : displayMode.shortBadge,
                      tone: displayMode == DisplayModeOverride.auto
                          ? StatusTone.neutral
                          : StatusTone.success,
                    ),
                    actionLabel: AppStrings.of(context).setDisplay,
                    onPressed: () => _openDisplayModeModal(displayMode),
                  ),
                  Builder(
                    builder: (ctx) {
                      final activeLocale =
                          ref.watch(appLocaleProvider).value ?? AppLocale.id;
                      final s = AppStrings.of(ctx);
                      return _SettingsActionTile(
                        icon: FontAwesomeIcons.globe,
                        iconBg: AppColors.infoSoft,
                        iconColor: AppColors.info,
                        title: s.appLanguageTitle,
                        subtitle: activeLocale.displayName,
                        badge: StatusPill(
                          label: activeLocale.code.toUpperCase(),
                          tone: activeLocale == AppLocale.en
                              ? StatusTone.info
                              : StatusTone.neutral,
                        ),
                        actionLabel: s.setLanguage,
                        onPressed: _openLanguageModal,
                      );
                    },
                  ),
                  if (supportsHomeShortcut)
                    _SettingsActionTile(
                      icon: FontAwesomeIcons.plus,
                      iconBg: AppColors.brandAccentSoft,
                      iconColor: AppColors.brandAccent,
                      title: 'Shortcut Beranda Android',
                      subtitle:
                          'Tambahkan ikon "${brand.storeName}" ke layar beranda perangkat.',
                      actionLabel: 'Buat Shortcut',
                      onPressed: () => _pinHomeShortcut(brand),
                    ),
                ],
              ),

              const SizedBox(height: 22),

              // Group 2: Pembayaran & Data Lokal
              _SettingsSectionLabel(
                title: AppStrings.of(context).isEn
                    ? 'Payments & Local Data'
                    : 'Pembayaran & Data Lokal',
              ),
              const SizedBox(height: 8),
              _SettingsGroupCard(
                children: [
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.qrcode,
                    iconBg: AppColors.infoSoft,
                    iconColor: AppColors.info,
                    title: AppStrings.of(context).isEn
                        ? 'Offline Merchant QRIS'
                        : 'QRIS Merchant Offline',
                    subtitle: brand.qrisNmid.isNotEmpty
                        ? 'NMID: ${brand.qrisNmid}'
                        : (hasQrisFile
                            ? (AppStrings.of(context).isEn
                                ? 'Custom QRIS image saved on this device.'
                                : 'Gambar QRIS custom tersimpan di perangkat.')
                            : (AppStrings.of(context).isEn
                                ? 'No custom QRIS image yet (using placeholder).'
                                : 'Belum ada gambar QRIS custom (menggunakan placeholder).')),
                    badge: StatusPill(
                      label: hasQrisFile
                          ? AppStrings.of(context).active
                          : 'Default',
                      tone: hasQrisFile ? StatusTone.success : StatusTone.neutral,
                    ),
                    actionLabel: AppStrings.of(context).setQris,
                    actionIcon: FontAwesomeIcons.qrcode,
                    onPressed: _openQrisModal,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.floppyDisk,
                    iconBg: AppColors.brandAccentSoft,
                    iconColor: AppColors.brandAccent,
                    title: 'Backup Database (.sqlite)',
                    subtitle: AppStrings.of(context).isEn
                        ? 'Save a full offline copy of menu, transactions, and reports.'
                        : 'Simpan salinan penuh menu, transaksi, dan laporan secara offline.',
                    actionLabel: 'Backup',
                    actionVariant: TouchButtonVariant.accent,
                    loading: _busyBackup,
                    onPressed: _backupDatabase,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.rotateLeft,
                    iconBg: AppColors.surfaceSubtle,
                    iconColor: AppColors.textSecondary,
                    title: 'Restore Database (.sqlite)',
                    subtitle: AppStrings.of(context).isEn
                        ? 'Restore all store data from a previous .sqlite backup file.'
                        : 'Pulihkan seluruh data toko dari file cadangan .sqlite sebelumnya.',
                    actionLabel: 'Restore',
                    loading: _busyRestore,
                    onPressed: _restoreDatabase,
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 14 : 18,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.infoSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const FaIcon(
                            FontAwesomeIcons.bell,
                            size: 15,
                            color: AppColors.info,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.of(context).backupReminderTitle,
                                style: AppTextStyles.bodySemiBold,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppStrings.of(context).backupReminderDesc,
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Switch.adaptive(
                          key: const Key('backup_reminder_toggle'),
                          value: ref.watch(backupReminderEnabledProvider).value ??
                              true,
                          activeTrackColor: AppColors.brandPrimary,
                          onChanged: (enabled) => ref
                              .read(backupRepositoryProvider)
                              .setBackupReminderEnabled(enabled),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // Group 3: Aplikasi & Bantuan
              _SettingsSectionLabel(
                  title: AppStrings.of(context).settingsSectionApp),
              const SizedBox(height: 8),
              _SettingsGroupCard(
                children: [
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.arrowsRotate,
                    iconBg: AppColors.infoSoft,
                    iconColor: AppColors.info,
                    title: AppStrings.of(context).appUpdateTitle,
                    subtitle: updateState.availableUpdate != null
                        ? 'Versi baru v${updateState.availableUpdate!.latestVersion} siap diunduh.'
                        : 'Versi saat ini v${updateState.currentVersion} (opsional saat online).',
                    badge: updateState.availableUpdate != null
                        ? StatusPill(
                            label: 'v${updateState.availableUpdate!.latestVersion}',
                            tone: StatusTone.info,
                            tabular: true,
                          )
                        : StatusPill(
                            label: 'v${updateState.currentVersion}',
                            tone: StatusTone.neutral,
                            tabular: true,
                          ),
                    actionLabel: updateState.availableUpdate != null
                        ? 'Update'
                        : 'Cek Update',
                    actionVariant: updateState.availableUpdate != null
                        ? TouchButtonVariant.info
                        : TouchButtonVariant.outline,
                    loading: updateState.isChecking,
                    onPressed: _checkUpdates,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.triangleExclamation,
                    iconBg: AppColors.warningSoft,
                    iconColor: AppColors.warning,
                    title: 'Laporkan Bug',
                    subtitle: errCount > 0
                        ? '$errCount log error lokal siap dilampirkan otomatis.'
                        : 'Kirim laporan kendala langsung dari aplikasi.',
                    actionLabel: AppStrings.of(context).reportBtn,
                    onPressed: () => showIssueReportModal(
                      context,
                      appVersion: updateState.currentVersion,
                      initialIsFeature: false,
                    ),
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.lightbulb,
                    iconBg: AppColors.surfaceSubtle,
                    iconColor: AppColors.brandPrimary,
                    title: 'Usulkan Fitur',
                    subtitle:
                        'Punya ide fitur untuk operasional UMKM? Kirim langsung ke developer.',
                    actionLabel: 'Usulkan',
                    onPressed: () => showIssueReportModal(
                      context,
                      appVersion: updateState.currentVersion,
                      initialIsFeature: true,
                    ),
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.heart,
                    iconBg: AppColors.brandAccentSoft,
                    iconColor: AppColors.brandAccent,
                    title: 'Dukung Pengembangan (Opsional)',
                    subtitle:
                        'Kasir inti SakuPOS gratis tanpa batas transaksi & tanpa iklan. Jika terbantu, Anda bisa mendukung secara sukarela.',
                    actionLabel: 'Support',
                    actionVariant: TouchButtonVariant.subtle,
                    onPressed: _openDonation,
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

class _SettingsSectionLabel extends StatelessWidget {
  const _SettingsSectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: AppTextStyles.label.copyWith(
          color: AppColors.textMuted,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.border,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsActionTile extends StatelessWidget {
  const _SettingsActionTile({
    this.leading,
    this.icon,
    this.iconBg,
    this.iconColor,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.actionLabel,
    this.actionIcon,
    this.actionVariant = TouchButtonVariant.outline,
    this.loading = false,
    required this.onPressed,
  });

  final Widget? leading;
  final FaIconData? icon;
  final Color? iconBg;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final Widget? badge;
  final String actionLabel;
  final FaIconData? actionIcon;
  final TouchButtonVariant actionVariant;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isCompact = isCompactMobileContext(context);
    final leadingIcon = leading ??
        Container(
          width: isCompact ? 36 : 40,
          height: isCompact ? 36 : 40,
          decoration: BoxDecoration(
            color: iconBg ?? AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: FaIcon(
            icon ?? FontAwesomeIcons.gear,
            size: isCompact ? 15 : 16,
            color: iconColor ?? AppColors.textPrimary,
          ),
        );

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              title,
              style: AppTextStyles.bodySemiBold.copyWith(
                fontSize: isCompact ? 13 : null,
              ),
            ),
            ?badge,
          ],
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: AppTextStyles.caption,
          maxLines: isCompact ? 3 : 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    final actionButton = TouchButton(
      label: actionLabel,
      icon: actionIcon,
      variant: actionVariant,
      minHeight: 36,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 14,
        vertical: 6,
      ),
      loading: loading,
      onPressed: onPressed,
    );

    if (isCompact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leadingIcon,
                const SizedBox(width: 12),
                Expanded(child: textBlock),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: actionButton,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          leadingIcon,
          const SizedBox(width: 14),
          Expanded(child: textBlock),
          const SizedBox(width: 14),
          actionButton,
        ],
      ),
    );
  }
}

class _BrandMiniPreview extends StatelessWidget {
  const _BrandMiniPreview({required this.brand});

  final BrandSettings brand;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceHover,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      alignment: Alignment.center,
      child: brand.hasCustomLogo
          ? buildLocalImageWidget(
              brand.logoPath,
              width: 32,
              height: 32,
              fit: BoxFit.contain,
            )
          : brand.usesDefaultSeporsiLogo
              ? Image.asset(
                  'assets/images/sakupos_icon.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.contain,
                )
              : Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.brandPrimary,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    brand.monogram,
                    style: AppTextStyles.captionMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
    );
  }
}

/// Focused modal dialog for editing brand logo, store name, tagline, and invoice prefix.
class _BrandSettingsDialog extends ConsumerStatefulWidget {
  const _BrandSettingsDialog();

  @override
  ConsumerState<_BrandSettingsDialog> createState() =>
      _BrandSettingsDialogState();
}

class _BrandSettingsDialogState extends ConsumerState<_BrandSettingsDialog> {
  final _storeNameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _invoicePrefixCtrl = TextEditingController();
  bool _loaded = false;
  bool _busyBrand = false;
  bool _busyLogo = false;
  String? _error;

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _taglineCtrl.dispose();
    _invoicePrefixCtrl.dispose();
    super.dispose();
  }

  Future<void> _uploadLogo() async {
    if (_busyLogo) return;
    setState(() {
      _busyLogo = true;
      _error = null;
    });
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      if (picked == null) {
        if (mounted) setState(() => _busyLogo = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) setState(() => _error = 'Gagal membaca file logo.');
        return;
      }
      await ref.read(backupRepositoryProvider).saveBrandLogoBytes(
            bytes: bytes,
            fileName: picked.name,
          );
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal mengunggah logo: $e');
    } finally {
      if (mounted) setState(() => _busyLogo = false);
    }
  }

  Future<void> _resetLogo() async {
    await ref.read(backupRepositoryProvider).clearBrandLogo();
  }

  Future<void> _save() async {
    if (_busyBrand) return;
    setState(() {
      _busyBrand = true;
      _error = null;
    });
    try {
      await ref.read(backupRepositoryProvider).saveBrandIdentity(
            storeName: _storeNameCtrl.text,
            storeTagline: _taglineCtrl.text,
            invoicePrefix: _invoicePrefixCtrl.text,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busyBrand = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);

    if (!_loaded && settings.isNotEmpty) {
      _loaded = true;
      _storeNameCtrl.text = brand.storeName;
      _taglineCtrl.text = brand.storeTagline;
      _invoicePrefixCtrl.text = brand.invoicePrefix;
    }

    final previewPrefix = _invoicePrefixCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final invoicePreview =
        '${previewPrefix.isEmpty ? kDefaultInvoicePrefix : previewPrefix}-${toCompactDate(DateTime.now())}-001';

    final compact = isCompactMobileContext(context);

    Widget buildLogoPreviewBox() => Container(
      width: compact ? 96 : 112,
      height: compact ? 76 : 88,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceHover,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      alignment: Alignment.center,
      child: brand.hasCustomLogo
          ? buildLocalImageWidget(
              brand.logoPath,
              width: compact ? 76 : 92,
              height: compact ? 56 : 68,
              fit: BoxFit.contain,
            )
          : brand.usesDefaultSeporsiLogo
              ? Image.asset(
                  'assets/images/sakupos_icon.png',
                  height: compact ? 50 : 60,
                  fit: BoxFit.contain,
                )
              : Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.brandPrimary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    brand.monogram,
                    style: AppTextStyles.h2.copyWith(color: Colors.white),
                  ),
                ),
    );

    Widget buildLogoControls() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Logo Toko', style: AppTextStyles.bodySemiBold),
        const SizedBox(height: 2),
        Text(
          'Gunakan gambar PNG/JPG transparan atau rasio kotak.',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TouchButton(
              label: 'Unggah Logo',
              icon: FontAwesomeIcons.pen,
              variant: TouchButtonVariant.outline,
              minHeight: 36,
              loading: _busyLogo,
              onPressed: _uploadLogo,
            ),
            if (brand.hasCustomLogo)
              TouchButton(
                label: 'Reset',
                icon: FontAwesomeIcons.trash,
                variant: TouchButtonVariant.subtle,
                minHeight: 36,
                onPressed: _resetLogo,
              ),
          ],
        ),
      ],
    );

    Widget buildStoreNameField() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Nama Aplikasi / Toko', style: AppTextStyles.captionMedium),
        const SizedBox(height: 4),
        TextField(
          controller: _storeNameCtrl,
          decoration: const InputDecoration(
            hintText: 'Contoh: Kedai Kopi Nusantara',
          ),
        ),
      ],
    );

    Widget buildInvoicePrefixField() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Prefix Nomor Nota', style: AppTextStyles.captionMedium),
        const SizedBox(height: 4),
        TextField(
          controller: _invoicePrefixCtrl,
          maxLength: 6,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
          ],
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'INV', counterText: ''),
        ),
      ],
    );

    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Identitas & Branding Aplikasi', style: AppTextStyles.h2),
                        Text(
                          'Logo, nama usaha, tagline, dan format nomor nota.',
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
                    onPressed: _busyBrand
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Pure Logo Preview + Upload/Reset
              if (compact) ...[
                Center(child: buildLogoPreviewBox()),
                const SizedBox(height: 12),
                buildLogoControls(),
              ] else
                Row(
                  children: [
                    buildLogoPreviewBox(),
                    const SizedBox(width: 14),
                    Expanded(child: buildLogoControls()),
                  ],
                ),
              const SizedBox(height: 16),

              if (compact) ...[
                buildStoreNameField(),
                const SizedBox(height: 10),
                buildInvoicePrefixField(),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: buildStoreNameField()),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: buildInvoicePrefixField()),
                  ],
                ),
              const SizedBox(height: 10),
              Text('Tagline / Subjudul', style: AppTextStyles.captionMedium),
              const SizedBox(height: 4),
              TextField(
                controller: _taglineCtrl,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Mini POS & CMS atau Coffee & Bakery',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Format nomor nota: $invoicePreview',
                style: AppTextStyles.numericCaption,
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
                        onPressed: _busyBrand
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TouchButton(
                        label: 'Simpan',
                        icon: FontAwesomeIcons.check,
                        variant: TouchButtonVariant.primary,
                        expanded: true,
                        loading: _busyBrand,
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
                      onPressed: _busyBrand
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    TouchButton(
                      label: 'Simpan',
                      icon: FontAwesomeIcons.check,
                      variant: TouchButtonVariant.primary,
                      loading: _busyBrand,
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

/// Focused modal dialog for managing offline QRIS merchant image and NMID.
class _QrisSettingsDialog extends ConsumerStatefulWidget {
  const _QrisSettingsDialog();

  @override
  ConsumerState<_QrisSettingsDialog> createState() =>
      _QrisSettingsDialogState();
}

class _QrisSettingsDialogState extends ConsumerState<_QrisSettingsDialog> {
  final _nmidCtrl = TextEditingController();
  bool _loaded = false;
  bool _busyQris = false;
  bool _savingNmid = false;
  String? _error;

  @override
  void dispose() {
    _nmidCtrl.dispose();
    super.dispose();
  }

  Future<void> _uploadQris() async {
    if (_busyQris) return;
    setState(() {
      _busyQris = true;
      _error = null;
    });
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      if (picked == null) {
        if (mounted) setState(() => _busyQris = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) setState(() => _error = 'Gagal membaca file gambar QRIS.');
        return;
      }
      await ref.read(backupRepositoryProvider).saveQrisImageBytes(
            bytes: bytes,
            fileName: picked.name,
          );
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal mengunggah QRIS: $e');
    } finally {
      if (mounted) setState(() => _busyQris = false);
    }
  }

  Future<void> _removeQris() async {
    await ref.read(backupRepositoryProvider).clearQrisImage();
  }

  Future<void> _saveNmid() async {
    if (_savingNmid) return;
    setState(() => _savingNmid = true);
    try {
      await ref
          .read(backupRepositoryProvider)
          .setSetting('qris_nmid', _nmidCtrl.text.trim());
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _savingNmid = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);

    if (!_loaded && settings.isNotEmpty) {
      _loaded = true;
      _nmidCtrl.text = brand.qrisNmid;
    }

    final hasQrisFile = hasValidQrisImage(brand.qrisImagePath);
    final compact = isCompactMobileContext(context);

    Widget buildQrisPreviewBox() => Container(
      width: 112,
      height: 112,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.surfaceHover,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: buildQrisImageWidget(brand.qrisImagePath, width: 100, height: 100),
    );

    Widget buildQrisControls() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Merchant: ${brand.storeName}', style: AppTextStyles.bodySemiBold),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TouchButton(
              label: 'Unggah QRIS',
              icon: FontAwesomeIcons.qrcode,
              variant: TouchButtonVariant.outline,
              minHeight: 36,
              loading: _busyQris,
              onPressed: _uploadQris,
            ),
            if (hasQrisFile)
              TouchButton(
                label: 'Hapus',
                icon: FontAwesomeIcons.trash,
                variant: TouchButtonVariant.subtle,
                minHeight: 36,
                onPressed: _removeQris,
              ),
          ],
        ),
      ],
    );

    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('QRIS Merchant Offline', style: AppTextStyles.h2),
                        Text(
                          'Gambar QRIS ditampilkan saat kasir memilih metode QRIS.',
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
                    onPressed: _savingNmid
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (compact) ...[
                Center(child: buildQrisPreviewBox()),
                const SizedBox(height: 12),
                buildQrisControls(),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildQrisPreviewBox(),
                    const SizedBox(width: 14),
                    Expanded(child: buildQrisControls()),
                  ],
                ),
              const SizedBox(height: 16),

              Text('NMID QRIS (Opsional)', style: AppTextStyles.captionMedium),
              const SizedBox(height: 4),
              TextField(
                controller: _nmidCtrl,
                decoration: const InputDecoration(
                  hintText: 'ID102003004005',
                ),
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
                        onPressed: _savingNmid
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TouchButton(
                        label: 'Simpan',
                        icon: FontAwesomeIcons.check,
                        variant: TouchButtonVariant.primary,
                        expanded: true,
                        loading: _savingNmid,
                        onPressed: _saveNmid,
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
                      onPressed: _savingNmid
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    TouchButton(
                      label: 'Simpan',
                      icon: FontAwesomeIcons.check,
                      variant: TouchButtonVariant.primary,
                      loading: _savingNmid,
                      onPressed: _saveNmid,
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


/// Focused split-view modal for editing receipt / bill template
/// with an interactive live offline ReceiptBillView preview.
/// Store logo is read-only here and follows the logo uploaded in Brand Settings.
class _BillTemplateSettingsDialog extends ConsumerStatefulWidget {
  const _BillTemplateSettingsDialog();

  @override
  ConsumerState<_BillTemplateSettingsDialog> createState() =>
      _BillTemplateSettingsDialogState();
}

class _BillTemplateSettingsDialogState
    extends ConsumerState<_BillTemplateSettingsDialog> {
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  bool _showLogo = true;
  String _paperWidth = kDefaultBillPaperWidth;
  bool _autoPreview = false;
  bool _loaded = false;
  bool _busySave = false;
  String? _error;
  int _mobileTabIndex = 0; // 0 = Pengaturan, 1 = Live Preview Bill

  @override
  void dispose() {
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busySave) return;
    setState(() {
      _busySave = true;
      _error = null;
    });
    try {
      await ref.read(backupRepositoryProvider).saveBillTemplateSettings(
            storeAddress: _addressCtrl.text,
            storePhone: _phoneCtrl.text,
            receiptFooter: _footerCtrl.text,
            billShowLogo: _showLogo,
            billPaperWidth: _paperWidth,
            billAutoPreview: _autoPreview,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busySave = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);

    if (!_loaded && settings.isNotEmpty) {
      _loaded = true;
      _addressCtrl.text = brand.storeAddress;
      _phoneCtrl.text = brand.storePhone;
      _footerCtrl.text = brand.receiptFooter;
      _showLogo = brand.billShowLogo;
      _paperWidth = brand.billPaperWidth;
      _autoPreview = brand.billAutoPreview;
    }

    final livePreviewBrand = brand.copyWith(
      storeAddress: _addressCtrl.text,
      storePhone: _phoneCtrl.text,
      receiptFooter: _footerCtrl.text,
      billShowLogo: _showLogo,
      billPaperWidth: _paperWidth,
      billAutoPreview: _autoPreview,
    );

    final sampleInvoice =
        '${brand.invoicePrefix}-${toCompactDate(DateTime.now())}-001';
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isStackedTabs = screenWidth < 760;

    final formPane = SingleChildScrollView(
      padding: EdgeInsets.only(right: isStackedTabs ? 0 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceHover,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                _BrandMiniPreview(brand: brand),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Logo pada Struk', style: AppTextStyles.bodySemiBold),
                      Text(
                        'Otomatis mengikuti logo yang diunggah di Identitas & Branding Aplikasi.',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Text('Alamat Toko (Opsional)', style: AppTextStyles.captionMedium),
          const SizedBox(height: 4),
          TextField(
            controller: _addressCtrl,
            maxLength: 160,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Contoh: Jl. Merdeka No. 12, Bandung',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),

          Text(
            'No. Telepon / WhatsApp (Opsional)',
            style: AppTextStyles.captionMedium,
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _phoneCtrl,
            maxLength: 32,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Contoh: 0812-3456-7890',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),

          Text('Catatan Footer Struk', style: AppTextStyles.captionMedium),
          const SizedBox(height: 4),
          TextField(
            controller: _footerCtrl,
            maxLength: 160,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Terima kasih atas kunjungan Anda!',
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),

          Text('Ukuran Kertas Preview', style: AppTextStyles.captionMedium),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final w in ['58mm', '80mm']) ...[
                if (w == '80mm') const SizedBox(width: 8),
                Expanded(
                  child: TouchButton(
                    label: isStackedTabs
                        ? w
                        : (w == '58mm' ? '58mm (Kompak)' : '80mm (Lebar)'),
                    variant: _paperWidth == w
                        ? TouchButtonVariant.primary
                        : TouchButtonVariant.outline,
                    expanded: true,
                    minHeight: 40,
                    onPressed: () => setState(() => _paperWidth = w),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Tampilkan Logo di Bill',
              style: AppTextStyles.bodySemiBold,
            ),
            subtitle: Text(
              'Menampilkan logo toko di bagian atas struk.',
              style: AppTextStyles.caption,
            ),
            value: _showLogo,
            onChanged: (v) => setState(() => _showLogo = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Buka Bill Otomatis Setelah Bayar',
              style: AppTextStyles.bodySemiBold,
            ),
            subtitle: Text(
              'Langsung menampilkan Preview Bill setiap transaksi selesai.',
              style: AppTextStyles.caption,
            ),
            value: _autoPreview,
            onChanged: (v) => setState(() => _autoPreview = v),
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
        ],
      ),
    );

    final previewPane = Container(
      margin: EdgeInsets.only(left: isStackedTabs ? 0 : 16),
      padding: EdgeInsets.all(isStackedTabs ? 12 : 16),
      decoration: BoxDecoration(
        color: AppColors.bgCanvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            'LIVE PREVIEW BILL (${_paperWidth.toUpperCase()})',
            style: AppTextStyles.label.copyWith(
              color: AppColors.textMuted,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: SingleChildScrollView(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ReceiptBillView(
                    brand: livePreviewBrand,
                    invoiceNo: sampleInvoice,
                    createdAt: DateTime.now(),
                    cashierName: 'Kasir Demo',
                    orderType: 'dine_in',
                    paymentMethod: 'cash',
                    items: const [
                      ReceiptBillLine(
                        itemName: 'Kopi Susu Gula Aren',
                        unitPrice: 18000,
                        qty: 2,
                        lineTotal: 36000,
                      ),
                      ReceiptBillLine(
                        itemName: 'Paket Hemat Pagi',
                        unitPrice: 10000,
                        qty: 1,
                        lineTotal: 10000,
                        isBundle: true,
                      ),
                    ],
                    subtotal: 46000,
                    discountAmount: 4600,
                    totalAmount: 41400,
                    cashReceived: 50000,
                    changeAmount: 8600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Dialog(
      insetPadding: isStackedTabs
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, maxHeight: 680),
        child: Padding(
          padding: EdgeInsets.all(isStackedTabs ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Template Struk & Preview Bill',
                          style: AppTextStyles.h2.copyWith(
                            fontSize: isStackedTabs ? 16 : null,
                          ),
                        ),
                        if (!isStackedTabs)
                          Text(
                            'Atur identitas alamat, catatan footer, dan ukuran struk digital offline. Logo otomatis mengikuti foto logo toko.',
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
                    onPressed:
                        _busySave ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              if (isStackedTabs) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const Key('bill_tab_settings'),
                          onTap: () => setState(() => _mobileTabIndex = 0),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _mobileTabIndex == 0
                                  ? AppColors.brandPrimary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              'Pengaturan',
                              style: AppTextStyles.captionMedium.copyWith(
                                color: _mobileTabIndex == 0
                                    ? Colors.white
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: InkWell(
                          key: const Key('bill_tab_preview'),
                          onTap: () => setState(() => _mobileTabIndex = 1),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _mobileTabIndex == 1
                                  ? AppColors.brandPrimary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              'Live Preview Bill',
                              style: AppTextStyles.captionMedium.copyWith(
                                color: _mobileTabIndex == 1
                                    ? Colors.white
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
              ],
              const SizedBox(height: 12),
              Expanded(
                child: isStackedTabs
                    ? (_mobileTabIndex == 0 ? formPane : previewPane)
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: formPane),
                          Container(width: 1, color: AppColors.border),
                          Expanded(flex: 5, child: previewPane),
                        ],
                      ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isStackedTabs)
                    Expanded(
                      child: TouchButton(
                        label: AppStrings.of(context).cancel,
                        variant: TouchButtonVariant.outline,
                        expanded: true,
                        onPressed: _busySave
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    )
                  else
                    TouchButton(
                      label: AppStrings.of(context).cancel,
                      variant: TouchButtonVariant.outline,
                      onPressed: _busySave
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  const SizedBox(width: 10),
                  if (isStackedTabs)
                    Expanded(
                      flex: 2,
                      child: TouchButton(
                        label: 'Simpan Template',
                        icon: FontAwesomeIcons.check,
                        variant: TouchButtonVariant.primary,
                        expanded: true,
                        loading: _busySave,
                        onPressed: _save,
                      ),
                    )
                  else
                    TouchButton(
                      label: 'Simpan Template Bill',
                      icon: FontAwesomeIcons.check,
                      variant: TouchButtonVariant.primary,
                      loading: _busySave,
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

class _PrinterSettingsDialog extends ConsumerStatefulWidget {
  const _PrinterSettingsDialog();

  @override
  ConsumerState<_PrinterSettingsDialog> createState() =>
      _PrinterSettingsDialogState();
}

class _PrinterSettingsDialogState
    extends ConsumerState<_PrinterSettingsDialog> {
  List<BluetoothPrinterDevice> _devices = const [];
  bool _loadingDevices = false;
  bool _testingPrint = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    if (supportsBluetoothThermalPrinter) {
      _loadPairedDevices();
    }
  }

  Future<void> _loadPairedDevices() async {
    setState(() {
      _loadingDevices = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      final list = await getPairedBluetoothPrinters();
      if (!mounted) return;
      setState(() {
        _devices = list;
        _loadingDevices = false;
        if (list.isEmpty) {
          _statusMessage =
              'Belum ada perangkat Bluetooth ter-pair. Pasangkan printer di Pengaturan Bluetooth Android terlebih dahulu.';
          _statusIsError = false;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingDevices = false;
        _statusMessage = e.toString();
        _statusIsError = true;
      });
    }
  }

  Future<void> _selectDevice(
    BluetoothPrinterDevice device,
    PrinterSettings current,
  ) async {
    await ref.read(backupRepositoryProvider).savePrinterSettings(
          name: device.name,
          address: device.address,
          autoPrint: current.autoPrint,
        );
    if (!mounted) return;
    setState(() {
      _statusMessage = 'Printer "${device.name}" dipilih.';
      _statusIsError = false;
    });
  }

  Future<void> _toggleAutoPrint(PrinterSettings current, bool value) async {
    await ref.read(backupRepositoryProvider).savePrinterSettings(
          name: current.printerName,
          address: current.printerAddress,
          autoPrint: value,
        );
  }

  Future<void> _clearPrinter() async {
    await ref.read(backupRepositoryProvider).clearPrinterSettings();
    if (!mounted) return;
    setState(() {
      _statusMessage = 'Pengaturan printer dihapus.';
      _statusIsError = false;
    });
  }

  Future<void> _runTestPrint(
    BrandSettings brand,
    PrinterSettings printer,
  ) async {
    if (_testingPrint) return;
    setState(() {
      _testingPrint = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      final bytes = buildTestPrintBytes(
        brand: brand,
        printerName: printer.printerName,
      );
      await printEscPosBytes(address: printer.printerAddress, bytes: bytes);
      if (!mounted) return;
      setState(() {
        _testingPrint = false;
        _statusMessage = 'Test print berhasil dikirim ke ${printer.printerName}.';
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testingPrint = false;
        _statusMessage = e.toString();
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);
    final printer = PrinterSettings.fromMap(settings);
    final compact = isCompactMobileContext(context);

    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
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
                      FontAwesomeIcons.print,
                      size: 16,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Printer Thermal (ESC/POS)',
                            style: AppTextStyles.h2),
                        Text(
                          'ESC/POS ${brand.billPaperWidth} - mengikuti lebar kertas Template Struk.',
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
              const SizedBox(height: 16),

              if (!supportsBluetoothThermalPrinter)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.infoSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.info.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    'Cetak langsung ESC/POS tersedia di aplikasi Android & Windows Desktop. Pada Web, gunakan tombol Preview Bill / Simpan PNG.',
                    style: AppTextStyles.caption.copyWith(color: AppColors.info),
                  ),
                )
              else ...[
                // Selected printer card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.bgCanvas,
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
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  printer.hasPrinter
                                      ? printer.printerName
                                      : 'Belum Ada Printer Dipilih',
                                  style: AppTextStyles.bodySemiBold,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  printer.hasPrinter
                                      ? printer.printerAddress
                                      : 'Pilih printer dari daftar Bluetooth ter-pair di bawah.',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                          ),
                          StatusPill(
                            label: printer.hasPrinter ? 'Aktif' : 'Kosong',
                            tone: printer.hasPrinter
                                ? StatusTone.success
                                : StatusTone.neutral,
                          ),
                        ],
                      ),
                      if (printer.hasPrinter) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            TouchButton(
                              label: 'Test Print',
                              icon: FontAwesomeIcons.print,
                              variant: TouchButtonVariant.primary,
                              loading: _testingPrint,
                              onPressed: () => _runTestPrint(brand, printer),
                            ),
                            TouchButton(
                              label: 'Hapus Printer',
                              icon: FontAwesomeIcons.trashCan,
                              variant: TouchButtonVariant.outline,
                              onPressed: _clearPrinter,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Auto-Print setelah Bayar',
                    style: AppTextStyles.bodySemiBold,
                  ),
                  subtitle: Text(
                    'Otomatis mencetak struk ke printer Bluetooth begitu transaksi selesai.',
                    style: AppTextStyles.caption,
                  ),
                  value: printer.autoPrint,
                  onChanged: printer.hasPrinter
                      ? (v) => _toggleAutoPrint(printer, v)
                      : null,
                ),

                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Daftar Printer Tersedia',
                        style: AppTextStyles.bodySemiBold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _loadingDevices ? null : _loadPairedDevices,
                      icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 12),
                      label: const Text('Muat Ulang'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                if (_loadingDevices)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_devices.isNotEmpty)
                  ..._devices.map((device) {
                    final selected = printer.printerAddress == device.address;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _selectDevice(device, printer),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected
                                  ? AppColors.brandPrimary
                                  : AppColors.border,
                              width: selected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(device.name,
                                        style: AppTextStyles.bodySemiBold),
                                    Text(device.address,
                                        style: AppTextStyles.numericCaption),
                                  ],
                                ),
                              ),
                              if (selected)
                                const StatusPill(
                                  label: 'Dipilih',
                                  tone: StatusTone.success,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],

              if (_statusMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _statusIsError
                        ? AppColors.dangerSoft
                        : AppColors.successSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: AppTextStyles.caption.copyWith(
                      color:
                          _statusIsError ? AppColors.danger : AppColors.success,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
