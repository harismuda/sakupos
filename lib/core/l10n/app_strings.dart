import 'package:flutter/material.dart';

const String kSettingAppLocale = 'app_locale';

enum AppLocale {
  id('id', 'Bahasa Indonesia', Locale('id', 'ID')),
  en('en', 'English', Locale('en', 'US'));

  const AppLocale(this.code, this.displayName, this.flutterLocale);

  final String code;
  final String displayName;
  final Locale flutterLocale;

  static AppLocale parse(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'en':
      case 'en_us':
      case 'english':
        return AppLocale.en;
      default:
        return AppLocale.id;
    }
  }
}

/// Lightweight, 100% offline, type-safe localization table for SakuPOS (ID & EN).
/// Automatically reacts to `MaterialApp.router(locale: ...)` changes without restart.
class AppStrings {
  const AppStrings._(this.isEn);

  final bool isEn;

  factory AppStrings.fromLocale(AppLocale locale) =>
      AppStrings._(locale == AppLocale.en);

  static AppStrings of(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    return AppStrings._(locale?.languageCode == 'en');
  }

  // Common
  String get cancel => isEn ? 'Cancel' : 'Batal';
  String get close => isEn ? 'Close' : 'Tutup';
  String get save => isEn ? 'Save' : 'Simpan';
  String get delete => isEn ? 'Delete' : 'Hapus';
  String get active => isEn ? 'Active' : 'Aktif';
  String get later => isEn ? 'Later' : 'Nanti';

  // Navbar / PosTopBar
  String get tableList => isEn ? 'Tables' : 'Daftar Meja';
  String get tableListShort => isEn ? 'Tables' : 'Meja';
  String get backToTablesTooltip =>
      isEn ? 'Back to Table List' : 'Kembali ke Daftar Meja';
  String get history => isEn ? 'History' : 'Riwayat';
  String get todayHistory => isEn ? "Today's History" : 'Riwayat Hari Ini';
  String get cmsAdmin => 'CMS Admin';
  String get support => 'Support';
  String get openShift => isEn ? 'Open Shift' : 'Buka Shift';
  String get closeShift => isEn ? 'Close Shift' : 'Tutup Shift';
  String get shiftClosed => isEn ? 'Shift closed' : 'Shift tutup';
  String get switchUser => isEn ? 'Switch User' : 'Ganti User';

  // PIN Lock
  String get enterPinTitle =>
      isEn ? 'Enter 6-Digit PIN' : 'Masukkan 6 Digit PIN';
  String get enterPinSubtitle => isEn
      ? 'Sign in as Admin or Cashier to start.'
      : 'Masuk sebagai Admin atau Kasir untuk mulai.';

  // Table List Screen
  String get tableListSubtitle => isEn
      ? 'Pick a table for Dine In, resume an active Open Bill, or start an order without a table.'
      : 'Pilih meja untuk Dine In, lanjutkan Open Bill aktif, atau buat pesanan tanpa meja.';
  String get tableListSubtitleCompact => isEn
      ? 'Pick a table for Dine In or order without a table'
      : 'Pilih meja untuk Dine In atau tanpa meja';
  String get orderOnline => 'Order Online';
  String get takeAwayBtn => isEn
      ? '+ Order Without Table (Take Away)'
      : '+ Pesanan Tanpa Meja (Take Away)';
  String get takeAwayBtnCompact =>
      isEn ? '+ Order Without Table' : '+ Pesanan Tanpa Meja';
  String get allTables => isEn ? 'All Tables' : 'Semua Meja';
  String get allShort => isEn ? 'All' : 'Semua';
  String get available => isEn ? 'Available' : 'Kosong';
  String get occupiedOpenBill =>
      isEn ? 'Occupied / Open Bill' : 'Terisi / Open Bill';
  String get searchTableHint =>
      isEn ? 'Search table name or area...' : 'Cari nomor atau area meja...';
  String get colTableArea => isEn ? 'TABLE & AREA' : 'MEJA & AREA';
  String get colStatusSummary =>
      isEn ? 'STATUS & BILL SUMMARY' : 'STATUS & RINGKASAN BILL';
  String get colAction => isEn ? 'ACTION' : 'AKSI';
  String get availableForNewGuest =>
      isEn ? 'Available for new guest' : 'Tersedia untuk pelanggan baru';
  String get selectAndOrder =>
      isEn ? 'Select & Order' : 'Pilih & Input Menu';
  String get resumeOrder =>
      isEn ? 'Resume Order' : 'Lanjut Input Menu';
  String get selectShort => isEn ? 'Select' : 'Pilih';
  String get resumeShort => isEn ? 'Resume' : 'Lanjut';
  String get resumeBill => isEn ? 'Resume Bill' : 'Lanjut Bill';
  String get shiftNotOpenBanner => isEn
      ? 'Cashier shift is not open yet. Open a shift first before creating orders.'
      : 'Shift kasir belum dibuka. Buka shift terlebih dahulu sebelum membuat pesanan.';
  String get shiftNotOpenBannerCompact => isEn
      ? 'Open shift before creating orders.'
      : 'Buka shift sebelum membuat pesanan.';
  String get openShiftNow => isEn ? 'Open Shift Now' : 'Buka Shift Sekarang';
  String get backupReminderBanner => isEn
      ? "You haven't backed up in a while. Save your .sqlite file to keep store data safe."
      : 'Sudah lama belum backup data. Simpan file .sqlite agar data usaha tetap aman.';
  String get backupReminderBannerCompact =>
      isEn ? 'Database .sqlite backup due.' : 'Belum backup data .sqlite.';
  String get backupNow => isEn ? 'Backup Now' : 'Backup Sekarang';
  String savedOnlineTakeAwayHeader(int count) => isEn
      ? 'SAVED ORDERS: ONLINE & TAKE AWAY ($count)'
      : 'PESANAN TERSIMPAN: ONLINE & TAKE AWAY ($count)';

  // POS Catalog & Cart
  String get searchMenuHint =>
      isEn ? 'Search menu or bundles..' : 'Cari menu atau bundling..';
  String get noMatchingItem =>
      isEn ? 'No matching items' : 'Tidak ada item yang cocok';
  String get noMatchingItemSub => isEn
      ? 'Try another keyword or change category filter.'
      : 'Coba kata kunci lain atau ubah filter kategori.';
  String get orderTitle => isEn ? 'Order' : 'Pesanan';
  String get emptyCartTitle =>
      isEn ? 'Cart is still empty' : 'Keranjang masih kosong';
  String get emptyCartSub => isEn
      ? 'Tap a menu item or bundle to start an order.'
      : 'Ketuk menu atau paket bundling untuk mulai transaksi.';
  String get addNote => isEn ? 'Add note' : 'Tambah catatan';
  String get itemNoteTitle => isEn ? 'Item Note' : 'Catatan Item';
  String get itemNoteHint =>
      isEn ? 'e.g. less sugar, separate ice...' : 'Contoh: less sugar, es dipisah...';
  String get discount => isEn ? 'Discount' : 'Diskon';
  String get removeDiscount => isEn ? 'Remove Discount' : 'Hapus Diskon';
  String get subtotal => 'Subtotal';
  String get totalDue => isEn ? 'Total Due' : 'Total Bayar';
  String get saveOrder => isEn ? 'Save Order' : 'Simpan Pesanan';
  String get updateOrder => isEn ? 'Update Order' : 'Update Pesanan';
  String get viewCart => isEn ? 'View Cart' : 'Lihat Keranjang';

  // CMS Navigation
  String get cmsMenu => isEn ? 'Categories & Menu' : 'Kategori & Menu';
  String get cmsBundling => isEn ? 'Bundles' : 'Menu Bundling';
  String get cmsTables => isEn ? 'Tables' : 'Meja';
  String get cmsDiscounts => isEn ? 'Discounts' : 'Diskon';
  String get cmsExpenses => isEn ? 'Expenses' : 'Pengeluaran';
  String get cmsReports => isEn ? 'Reports' : 'Laporan';
  String get cmsUsers => isEn ? 'Users & PIN' : 'User & PIN';
  String get cmsSettings => isEn ? 'Settings' : 'Pengaturan';
  String get backToCashier => isEn ? 'Back to Cashier' : 'Kembali ke Kasir';

  // Settings Language Modal
  String get appLanguageTitle => isEn ? 'App Language' : 'Bahasa Aplikasi';
  String get appLanguageSubtitle => isEn
      ? 'Choose display language for Cashier and CMS.'
      : 'Pilih bahasa tampilan kasir dan CMS.';
  String get setLanguage => isEn ? 'Language' : 'Atur Bahasa';
  String get indonesianDesc => isEn
      ? 'Primary app language (Default)'
      : 'Bahasa utama aplikasi (Default)';
  String get englishDesc => isEn
      ? 'International English interface'
      : 'Tampilan antarmuka Bahasa Inggris';

  // Settings Page Sections & Tiles
  String get settingsTitle => isEn ? 'Settings' : 'Pengaturan';
  String get settingsSectionBrand =>
      isEn ? 'Brand & Display' : 'Identitas & Tampilan';
  String get settingsSectionData =>
      isEn ? 'Transactions & Data' : 'Transaksi & Data';
  String get settingsSectionApp =>
      isEn ? 'App & Support' : 'Aplikasi & Bantuan';
  String get storeBrandTitle =>
      isEn ? 'Store Identity & Logo' : 'Identitas & Logo Brand';
  String get setBrand => isEn ? 'Edit Brand' : 'Atur Brand';
  String get billTemplateTitle =>
      isEn ? 'Receipt Template & Preview' : 'Template Struk & Preview Bill';
  String get setTemplate => isEn ? 'Edit Template' : 'Atur Template';
  String get thermalPrinterTitle =>
      isEn ? 'Thermal Printer (ESC/POS)' : 'Printer Thermal (ESC/POS)';
  String get setPrinter => isEn ? 'Set Printer' : 'Atur Printer';
  String get displayModeTitle =>
      isEn ? 'Display Mode (Phone / Tablet)' : 'Mode Tampilan (HP / Tablet)';
  String get setDisplay => isEn ? 'Set Display' : 'Atur Tampilan';
  String get qrisTitle => isEn ? 'Static Merchant QRIS' : 'QRIS Statis Merchant';
  String get setQris => isEn ? 'Set QRIS' : 'Atur QRIS';
  String get backupDbTitle =>
      isEn ? 'Backup Database (.sqlite)' : 'Backup Database (.sqlite)';
  String get restoreDbTitle =>
      isEn ? 'Restore Database (.sqlite)' : 'Restore Database (.sqlite)';
  String get backupReminderTitle =>
      isEn ? 'Periodic Backup Reminder' : 'Pengingat Backup Berkala';
  String get backupReminderDesc => isEn
      ? 'Show .sqlite backup reminder every 7 days or 20 transactions.'
      : 'Tampilkan pengingat backup .sqlite setiap 7 hari atau 20 transaksi.';
  String get appUpdateTitle => isEn ? 'App Updates' : 'Pembaruan Aplikasi';
  String get checkUpdate => isEn ? 'Check Update' : 'Cek Update';
  String get reportBugTitle =>
      isEn ? 'Report Bug / Request Feature' : 'Laporkan Bug / Usul Fitur';
  String get reportBtn => isEn ? 'Report' : 'Laporkan';

  // Shift & Payment Modals
  String get openShiftModalTitle =>
      isEn ? 'Open Cashier Shift (Opening)' : 'Buka Shift Kasir (Opening)';
  String get openingCashLabel =>
      isEn ? 'Opening Drawer Cash (Rp)' : 'Modal Awal Laci (Rp)';
  String get closeShiftModalTitle =>
      isEn ? 'Close Cashier Shift (Blind Closing)' : 'Tutup Shift Kasir (Blind Closing)';
  String get actualCashLabel =>
      isEn ? 'Actual Physical Cash in Drawer (Rp)' : 'Total Uang Fisik di Laci (Rp)';
  String get confirmCloseShift =>
      isEn ? 'Confirm & Close Shift' : 'Konfirmasi & Tutup Shift';
  String get cashPaymentTitle => isEn ? 'Cash Payment' : 'Pembayaran Tunai';
  String get qrisPaymentTitle => isEn ? 'QRIS Payment' : 'Pembayaran QRIS';
  String get exactCash => isEn ? 'Exact Cash' : 'Uang Pas';
  String get changeLabel => isEn ? 'Change' : 'Kembalian';
  String get confirmPayment =>
      isEn ? 'Confirm Payment' : 'Konfirmasi Pembayaran';
}
