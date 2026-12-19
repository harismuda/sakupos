import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/utils/apk_installer.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/image_validator.dart';
import '../../core/utils/platform_file.dart';
import '../../core/utils/screen_layout.dart';
import '../db/app_database.dart';
import 'finance_repository.dart';

const String kDefaultStoreName = 'SakuPOS';
const String kDefaultStoreTagline = 'Mini POS & CMS';
const String kDefaultInvoicePrefix = 'INV';
const String kDefaultReceiptFooter = 'Terima kasih atas kunjungan Anda!';
const String kDefaultBillPaperWidth = '58mm';
const String kSettingLastBackupAt = 'last_backup_at';
const String kSettingBackupReminderSnoozedUntil =
    'backup_reminder_snoozed_until';
const String kSettingBackupReminderEnabled = 'backup_reminder_enabled';

/// Pure rule deciding whether the periodic `.sqlite` backup reminder should
/// be shown to the Admin (Issue #34).
bool isBackupReminderDue({
  required int transactionCount,
  DateTime? firstTransactionAt,
  DateTime? lastBackupAt,
  DateTime? snoozedUntil,
  DateTime? now,
}) {
  if (transactionCount <= 0) return false;
  final current = now ?? DateTime.now();
  if (snoozedUntil != null && current.isBefore(snoozedUntil)) {
    return false;
  }
  if (lastBackupAt != null) {
    return current.difference(lastBackupAt).inDays >= 7;
  }
  if (transactionCount >= 20) return true;
  if (firstTransactionAt != null &&
      current.difference(firstTransactionAt).inDays >= 7) {
    return true;
  }
  return false;
}

class PrinterSettings {
  const PrinterSettings({
    this.printerName = '',
    this.printerAddress = '',
    this.autoPrint = false,
  });

  final String printerName;
  final String printerAddress;
  final bool autoPrint;

  bool get hasPrinter => printerAddress.trim().isNotEmpty;

  factory PrinterSettings.fromMap(Map<String, String> map) {
    return PrinterSettings(
      printerName: (map['printer_bt_name'] ?? '').trim(),
      printerAddress: (map['printer_bt_address'] ?? '').trim(),
      autoPrint: (map['printer_auto_print'] ?? 'false') == 'true',
    );
  }
}

class BrandSettings {
  const BrandSettings({
    this.storeName = kDefaultStoreName,
    this.storeTagline = kDefaultStoreTagline,
    this.logoPath = '',
    this.invoicePrefix = kDefaultInvoicePrefix,
    this.qrisNmid = '',
    this.qrisImagePath = '',
    this.storeAddress = '',
    this.storePhone = '',
    this.receiptFooter = kDefaultReceiptFooter,
    this.billShowLogo = true,
    this.billPaperWidth = kDefaultBillPaperWidth,
    this.billAutoPreview = false,
  });

  final String storeName;
  final String storeTagline;
  final String logoPath;
  final String invoicePrefix;
  final String qrisNmid;
  final String qrisImagePath;
  final String storeAddress;
  final String storePhone;
  final String receiptFooter;
  final bool billShowLogo;
  final String billPaperWidth; // '58mm' | '80mm'
  final bool billAutoPreview;

  BrandSettings copyWith({
    String? storeName,
    String? storeTagline,
    String? logoPath,
    String? invoicePrefix,
    String? qrisNmid,
    String? qrisImagePath,
    String? storeAddress,
    String? storePhone,
    String? receiptFooter,
    bool? billShowLogo,
    String? billPaperWidth,
    bool? billAutoPreview,
  }) {
    return BrandSettings(
      storeName: storeName ?? this.storeName,
      storeTagline: storeTagline ?? this.storeTagline,
      logoPath: logoPath ?? this.logoPath,
      invoicePrefix: invoicePrefix ?? this.invoicePrefix,
      qrisNmid: qrisNmid ?? this.qrisNmid,
      qrisImagePath: qrisImagePath ?? this.qrisImagePath,
      storeAddress: storeAddress ?? this.storeAddress,
      storePhone: storePhone ?? this.storePhone,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      billShowLogo: billShowLogo ?? this.billShowLogo,
      billPaperWidth: billPaperWidth ?? this.billPaperWidth,
      billAutoPreview: billAutoPreview ?? this.billAutoPreview,
    );
  }

  bool get hasCustomLogo => hasValidLocalImage(logoPath);

  /// True when still using the built-in default SakuPOS branding without custom logo.
  bool get usesDefaultSeporsiLogo =>
      !hasCustomLogo &&
      storeName.trim().toLowerCase() == kDefaultStoreName.toLowerCase();

  /// Generates a crisp 1–2 letter monogram from [storeName] when custom brand has no uploaded logo yet.
  String get monogram {
    final words = storeName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'P';
    if (words.length == 1) {
      final w = words.first;
      return w.substring(0, w.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  /// Safe filename slug derived from [storeName] for CSV & backup exports.
  String get fileSlug {
    final slug = storeName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return slug.isEmpty ? 'pos' : slug;
  }

  factory BrandSettings.fromMap(Map<String, String> map) {
    final rawName = (map['store_name'] ?? '').trim();
    final rawTagline = (map['store_tagline'] ?? '').trim();
    final rawPrefix = (map['invoice_prefix'] ?? '').trim();
    final rawWidth = (map['bill_paper_width'] ?? '').trim();
    final hasFooterKey = map.containsKey('receipt_footer');
    final rawFooter = (map['receipt_footer'] ?? '').trim();
    return BrandSettings(
      storeName: rawName.isEmpty ? kDefaultStoreName : rawName,
      storeTagline: rawTagline.isEmpty ? kDefaultStoreTagline : rawTagline,
      logoPath: map['store_logo_path'] ?? '',
      invoicePrefix: rawPrefix.isEmpty ? kDefaultInvoicePrefix : rawPrefix,
      qrisNmid: map['qris_nmid'] ?? '',
      qrisImagePath: map['qris_image_path'] ?? '',
      storeAddress: (map['store_address'] ?? '').trim(),
      storePhone: (map['store_phone'] ?? '').trim(),
      receiptFooter: hasFooterKey ? rawFooter : kDefaultReceiptFooter,
      billShowLogo: (map['bill_show_logo'] ?? 'true') != 'false',
      billPaperWidth:
          (rawWidth == '80mm' || rawWidth == '58mm') ? rawWidth : kDefaultBillPaperWidth,
      billAutoPreview: (map['bill_auto_preview'] ?? 'false') == 'true',
    );
  }
}

/// Neutralizes CSV formula injection triggers (`=`, `+`, `-`, `@`, `\t`, `\r`)
/// and applies RFC 4180 quoting for commas, quotes, or newlines.
String sanitizeCsvCell(Object? v) {
  var s = (v ?? '').toString();
  if (s.isNotEmpty) {
    final first = s[0];
    if (first == '=' ||
        first == '+' ||
        first == '-' ||
        first == '@' ||
        first == '\t' ||
        first == '\r') {
      s = "'$s";
    }
  }
  if (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

class BackupException implements Exception {
  BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

class BackupRepository {
  BackupRepository(this._ref);

  final Ref _ref;

  AppDatabase get _db => _ref.read(appDatabaseProvider);

  bool get supportsSqliteFileBackup => kSupportsNativeSqliteBackup;

  Stream<Map<String, String>> watchSettings() {
    return _db.select(_db.appSettings).watch().map((rows) {
      return {for (final r in rows) r.key: r.value};
    });
  }

  Stream<BrandSettings> watchBrandSettings() {
    return watchSettings().map(BrandSettings.fromMap);
  }

  Stream<DisplayModeOverride> watchDisplayMode() {
    return watchSettings().map(
      (map) => parseDisplayModeOverride(map[kDisplayModeSettingKey]),
    );
  }

  Future<void> saveDisplayMode(DisplayModeOverride mode) async {
    await setSetting(kDisplayModeSettingKey, mode.storageValue);
    await syncNativeDisplayMode(mode.storageValue);
  }

  Stream<PrinterSettings> watchPrinterSettings() {
    return watchSettings().map(PrinterSettings.fromMap);
  }

  Future<void> savePrinterSettings({
    required String name,
    required String address,
    required bool autoPrint,
  }) async {
    await _db.transaction(() async {
      await setSetting('printer_bt_name', name.trim());
      await setSetting('printer_bt_address', address.trim());
      await setSetting('printer_auto_print', autoPrint ? 'true' : 'false');
    });
  }

  Future<void> clearPrinterSettings() async {
    await _db.transaction(() async {
      await setSetting('printer_bt_name', '');
      await setSetting('printer_bt_address', '');
      await setSetting('printer_auto_print', 'false');
    });
  }

  Future<BrandSettings> getBrandSettings() async {
    final rows = await _db.select(_db.appSettings).get();
    return BrandSettings.fromMap({for (final r in rows) r.key: r.value});
  }

  Future<String> getSetting(String key, {String fallback = ''}) async {
    final row = await (_db.select(_db.appSettings)
          ..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value ?? fallback;
  }

  Future<void> setSetting(String key, String value) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  /// Updates white-label brand identity settings atomically.
  Future<void> saveBrandIdentity({
    required String storeName,
    required String storeTagline,
    required String invoicePrefix,
  }) async {
    final cleanName = storeName.trim();
    if (cleanName.isEmpty) {
      throw BackupException('Nama aplikasi / toko wajib diisi.');
    }
    final cleanTagline = storeTagline.trim().isEmpty
        ? kDefaultStoreTagline
        : storeTagline.trim();
    final cleanPrefix = invoicePrefix
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final finalPrefix = cleanPrefix.isEmpty
        ? kDefaultInvoicePrefix
        : (cleanPrefix.length > 6 ? cleanPrefix.substring(0, 6) : cleanPrefix);

    await _db.transaction(() async {
      await setSetting('store_name', cleanName);
      await setSetting('store_tagline', cleanTagline);
      await setSetting('invoice_prefix', finalPrefix);
    });
  }

  /// Updates offline receipt / bill template settings atomically.
  Future<void> saveBillTemplateSettings({
    required String storeAddress,
    required String storePhone,
    required String receiptFooter,
    required bool billShowLogo,
    required String billPaperWidth,
    required bool billAutoPreview,
  }) async {
    String clamp(String raw, int maxLen) {
      final t = raw.trim();
      return t.length > maxLen ? t.substring(0, maxLen) : t;
    }

    final cleanAddress = clamp(storeAddress, 160);
    final cleanPhone = clamp(storePhone, 32);
    final cleanFooter = clamp(receiptFooter, 160);
    final cleanWidth =
        (billPaperWidth == '80mm' || billPaperWidth == '58mm')
            ? billPaperWidth
            : kDefaultBillPaperWidth;

    await _db.transaction(() async {
      await setSetting('store_address', cleanAddress);
      await setSetting('store_phone', cleanPhone);
      await setSetting('receipt_footer', cleanFooter);
      await setSetting('bill_show_logo', billShowLogo ? 'true' : 'false');
      await setSetting('bill_paper_width', cleanWidth);
      await setSetting('bill_auto_preview', billAutoPreview ? 'true' : 'false');
    });
  }

  /// Stores a custom brand logo locally (file copy on Native, data URI on Web).
  Future<String> saveBrandLogoBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final validationError = validateUploadedImageBytes(bytes);
    if (validationError != null) {
      throw BackupException(validationError);
    }
    final prevValue = await getSetting('store_logo_path');
    final savedValue = await saveLocalImageBytes(
      bytes: bytes,
      fileName: fileName,
      folderName: 'brand',
      filePrefix: 'brand_logo',
      previousValue: prevValue,
    );
    await setSetting('store_logo_path', savedValue);
    return savedValue;
  }

  Future<void> clearBrandLogo() async {
    final prevValue = await getSetting('store_logo_path');
    if (prevValue.isNotEmpty) {
      await deleteLocalImage(prevValue);
    }
    await setSetting('store_logo_path', '');
  }

  /// Stores merchant QRIS image locally (on-device file on Native, data URI in SQLite on Web).
  Future<String> saveQrisImageBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty) {
      throw BackupException('File gambar QRIS kosong.');
    }
    final prevValue = await getSetting('qris_image_path');
    final savedValue = await saveQrisBytesLocally(
      bytes: bytes,
      fileName: fileName,
      previousValue: prevValue,
    );
    await setSetting('qris_image_path', savedValue);
    return savedValue;
  }

  Future<void> clearQrisImage() async {
    final prevValue = await getSetting('qris_image_path');
    if (prevValue.isNotEmpty) {
      await deleteSavedQrisLocally(prevValue);
    }
    await setSetting('qris_image_path', '');
  }

  /// Creates a self-contained `.sqlite` snapshot using SQLite `VACUUM INTO` (Native).
  Future<String> createDatabaseBackup() async {
    if (!kSupportsNativeSqliteBackup) {
      throw BackupException(
        'Backup file .sqlite tersedia saat dijalankan di tablet/desktop (Android & Windows).',
      );
    }
    final brand = await getBrandSettings();
    final now = DateTime.now();
    final stamp =
        '${toCompactDate(now)}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final backupPath =
        await prepareBackupFilePath('${brand.fileSlug}_backup_$stamp.sqlite');

    final escaped = backupPath.replaceAll("'", "''");
    await _db.customStatement("VACUUM INTO '$escaped';");

    if (!await fileExistsAtPath(backupPath)) {
      throw BackupException('Gagal membuat file backup database.');
    }

    await shareBackupFile(backupPath, 'Backup Database ${brand.storeName}');
    await markBackupCompleted();
    return backupPath;
  }

  /// Records a completed backup timestamp and clears any active reminder snooze.
  Future<void> markBackupCompleted([DateTime? timestamp]) async {
    final when = (timestamp ?? DateTime.now()).toIso8601String();
    await setSetting(kSettingLastBackupAt, when);
    await setSetting(kSettingBackupReminderSnoozedUntil, '');
  }

  /// Snoozes the periodic backup reminder for [duration] (default 3 days).
  Future<void> snoozeBackupReminder({
    Duration duration = const Duration(days: 3),
    DateTime? now,
  }) async {
    final until = (now ?? DateTime.now()).add(duration).toIso8601String();
    await setSetting(kSettingBackupReminderSnoozedUntil, until);
  }

  /// Persists the selected app display language (`'id'` or `'en'`).
  Future<void> setAppLocale(AppLocale locale) async {
    await setSetting(kSettingAppLocale, locale.code);
  }

  /// Watches the active app display language (defaults to Indonesian).
  Stream<AppLocale> watchAppLocale() {
    return _db.select(_db.appSettings).watch().map((rows) {
      for (final r in rows) {
        if (r.key == kSettingAppLocale) {
          return AppLocale.parse(r.value);
        }
      }
      return AppLocale.id;
    });
  }

  /// Enables or disables the periodic `.sqlite` backup reminder banner.
  Future<void> setBackupReminderEnabled(bool enabled) async {
    await setSetting(kSettingBackupReminderEnabled, enabled ? 'true' : 'false');
  }

  /// Watches whether the periodic backup reminder toggle is enabled (default true).
  Stream<bool> watchBackupReminderEnabled() {
    return _db.select(_db.appSettings).watch().map((rows) {
      for (final r in rows) {
        if (r.key == kSettingBackupReminderEnabled) {
          return r.value.trim().toLowerCase() != 'false';
        }
      }
      return true;
    });
  }

  /// Watches whether the Admin should be reminded to back up the `.sqlite` DB.
  Stream<bool> watchBackupReminderDue() {
    return _db.select(_db.appSettings).watch().asyncMap((rows) async {
      final map = {for (final r in rows) r.key: r.value};
      if ((map[kSettingBackupReminderEnabled] ?? 'true')
              .trim()
              .toLowerCase() ==
          'false') {
        return false;
      }
      final lastBackupAt = DateTime.tryParse(map[kSettingLastBackupAt] ?? '');
      final snoozedUntil = DateTime.tryParse(
        map[kSettingBackupReminderSnoozedUntil] ?? '',
      );
      final txs = await _db.select(_db.transactions).get();
      DateTime? firstTxAt;
      for (final tx in txs) {
        if (firstTxAt == null || tx.createdAt.isBefore(firstTxAt)) {
          firstTxAt = tx.createdAt;
        }
      }
      return isBackupReminderDue(
        transactionCount: txs.length,
        firstTransactionAt: firstTxAt,
        lastBackupAt: lastBackupAt,
        snoozedUntil: snoozedUntil,
      );
    });
  }

  /// Validates and restores a local `.sqlite` backup file, then reopens [AppDatabase].
  Future<void> restoreDatabaseFromBytes(Uint8List bytes) async {
    if (!kSupportsNativeSqliteBackup) {
      throw BackupException(
        'Restore file .sqlite tersedia saat dijalankan di tablet/desktop (Android & Windows).',
      );
    }
    if (bytes.length < 100) {
      throw BackupException('File backup rusak atau terlalu kecil.');
    }

    const expectedHeader = 'SQLite format 3\x00';
    final header = utf8.decode(bytes.sublist(0, 16), allowMalformed: true);
    if (header != expectedHeader) {
      throw BackupException(
        'File yang dipilih bukan file database SQLite (.sqlite) yang valid.',
      );
    }

    final targetPath = await resolveDatabaseFilePath();
    final dbController = _ref.read(appDatabaseProvider.notifier);
    await dbController.replaceAndReopen(() async {
      await replaceNativeSqliteFile(
        targetPath: targetPath,
        restoredBytes: bytes,
      );
    });
  }

  /// Exports the active financial report period to a local UTF-8 `.csv` file (Native & Web).
  Future<String> exportReportCsv({
    required FinancialReportData report,
    required DateTime startDate,
    required DateTime endDate,
    List<CashierShift> shifts = const [],
  }) async {
    final brand = await getBrandSettings();
    final startIso = toIsoDate(startDate);
    final endIso = toIsoDate(endDate);
    final fileName = 'laporan_${brand.fileSlug}_${startIso}_sd_$endIso.csv';

    String esc(Object? v) => sanitizeCsvCell(v);

    final buf = StringBuffer();
    buf.write('\uFEFF');
    buf.writeln(esc('LAPORAN KEUANGAN ${brand.storeName.toUpperCase()}'));
    buf.writeln('Periode,$startIso s/d $endIso');
    buf.writeln('Total Pemasukan (Rp),${report.totalIncome}');
    buf.writeln('Total Pengeluaran (Rp),${report.totalExpenses}');
    buf.writeln('Selisih Bersih (Rp),${report.netProfit}');
    buf.writeln('Jumlah Transaksi Lunas,${report.transactionCount}');
    buf.writeln('Jumlah Nota Void,${report.voidedCount}');
    buf.writeln('Total Nilai Void (Rp),${report.voidedAmount}');
    buf.writeln('Pembayaran Cash (Rp),${report.cashAmount}');
    buf.writeln('Pembayaran QRIS (Rp),${report.qrisAmount}');
    buf.writeln('Pesanan Dine In (Rp),${report.dineInAmount}');
    buf.writeln('Pesanan Online (Rp),${report.onlineAmount}');
    buf.writeln();

    buf.writeln('RIWAYAT TRANSAKSI');
    buf.writeln(
      'Waktu,No Nota,Status,Kasir,Tipe Pesanan,Metode Pembayaran,Subtotal,Diskon,Total Bayar,Uang Diterima,Kembalian,Void Oleh,Alasan Void',
    );
    for (final tx in report.transactions) {
      buf.writeln([
        esc(tx.createdAt.toIso8601String()),
        esc(tx.invoiceNo),
        esc(tx.status == 'voided' ? 'VOID' : 'Lunas'),
        esc(tx.cashierName),
        esc(tx.orderType == 'online' ? 'Online' : 'Dine In'),
        esc(tx.paymentMethod.toUpperCase()),
        tx.subtotal,
        tx.discountAmount,
        tx.totalAmount,
        tx.cashReceived,
        tx.changeAmount,
        esc(tx.voidedByName ?? ''),
        esc(tx.voidReason),
      ].join(','));
    }

    buf.writeln();
    buf.writeln('RIWAYAT PENGELUARAN');
    buf.writeln('Tanggal,Kategori,Nominal,Catatan');
    for (final exp in report.expenses) {
      buf.writeln([
        esc(exp.expenseDate),
        esc(exp.category),
        exp.amount,
        esc(exp.note),
      ].join(','));
    }

    if (shifts.isNotEmpty) {
      buf.writeln();
      buf.writeln('RIWAYAT SHIFT & SETORAN LACI KASIR');
      buf.writeln(
        'Shift ID,Status,Kasir Buka,Waktu Buka,Kasir Tutup,Waktu Tutup,Modal Awal,Penjualan Cash,Penjualan QRIS,Total Void,Uang Seharusnya,Uang di Laci,Selisih Kas,Keterangan Selisih,Catatan',
      );
      for (final s in shifts) {
        final diff = s.cashDifference;
        final diffLabel = diff == null
            ? 'Aktif'
            : diff == 0
                ? 'Pas'
                : diff > 0
                    ? 'Lebih'
                    : 'Kurang';
        buf.writeln([
          s.id,
          esc(s.status == 'closed' ? 'Tutup' : 'Aktif'),
          esc(s.openedByName),
          esc(s.openedAt.toIso8601String()),
          esc(s.closedByName ?? ''),
          esc(s.closedAt?.toIso8601String() ?? ''),
          s.openingCash,
          s.cashSales,
          s.qrisSales,
          s.voidAmount,
          s.expectedCash,
          s.actualCash ?? '',
          diff ?? '',
          esc(diffLabel),
          esc(s.closingNote),
        ].join(','));
      }
    }

    return saveAndShareCsv(
      fileName: fileName,
      csvContent: buf.toString(),
      subject: 'Laporan Keuangan ${brand.storeName} ($startIso - $endIso)',
    );
  }
}

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  ref.watch(appDatabaseProvider);
  return BackupRepository(ref);
});

final brandSettingsProvider = StreamProvider<BrandSettings>((ref) {
  return ref.watch(backupRepositoryProvider).watchBrandSettings();
});

final displayModeProvider = StreamProvider<DisplayModeOverride>((ref) {
  return ref.watch(backupRepositoryProvider).watchDisplayMode();
});

final printerSettingsProvider = StreamProvider<PrinterSettings>((ref) {
  return ref.watch(backupRepositoryProvider).watchPrinterSettings();
});

final backupReminderDueProvider = StreamProvider<bool>((ref) {
  return ref.watch(backupRepositoryProvider).watchBackupReminderDue();
});

final backupReminderEnabledProvider = StreamProvider<bool>((ref) {
  return ref.watch(backupRepositoryProvider).watchBackupReminderEnabled();
});

final appLocaleProvider = StreamProvider<AppLocale>((ref) {
  return ref.watch(backupRepositoryProvider).watchAppLocale();
});
