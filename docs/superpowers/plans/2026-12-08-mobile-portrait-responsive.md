# Dukungan Layar HP Android - Mode Portrait Responsif (Issue #12) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Membuka dukungan penuh layar HP Android mode *portrait* (`360-450dp`) untuk seluruh alur POS dan 7 modul CMS SakuPOS sesuai 16 board Penpot (`M01` - `M16`), sambil mempertahankan mode *landscape* tablet (termasuk Realme Pad Mini `893×533dp`) dan desktop 100% utuh.

**Architecture:** Menambahkan utilitas klasifikasi viewport terpusat `ScreenLayout` (`shortestSide < 500 && longestSide < 960`), mengunci orientasi native per jenis perangkat di `MainActivity.onCreate()` + `main.dart`/`app.dart`, lalu menambahkan cabang layout kompak (`width < 600`) langsung di widget POS, Modal, dan CMS yang sudah ada tanpa menggandakan state Riverpod maupun mengubah Drift SQLite.

**Tech Stack:** Flutter `3.47.1`, Dart `3.13.1`, Riverpod, GoRouter, Drift SQLite (schema v4 unchanged), Android Kotlin (`MainActivity.kt`).

**Spec:** [2026-12-08-mobile-portrait-responsive-design.md](../specs/2026-12-08-mobile-portrait-responsive-design.md)

## Global Constraints
- Kompatibilitas UMKM live: jangan ubah `applicationId` (`com.seporsi.seporsi_mini_pos`), nama DB (`seporsi_mini_pos.sqlite`), skema Drift v4, maupun perilaku tablet *landscape* (`1280×800` dan Realme Pad Mini `893×533dp`).
- Threshold HP vs Tablet: `kPhoneMaxShortestSide = 500.0`, `kPhoneMaxLongestSide = 960.0`, `kCompactMobileBreakpoint = 600.0`.
- Paritas penuh fitur CMS desktop: tidak menambah hard-delete produk/bundling; pertahankan `Switch` aktif, `Kelola Kategori`, 2 KPI pengeluaran (`Hari Ini` & `Bulan Ini`), dan `_UserEditorDialog`.
- Target sentuh tombol utama `>= 44dp`, semua nilai uang `int` Rupiah, font `Poppins`, token warna `AppColors`.
- Verifikasi akhir: `dart analyze` (`No issues found!`) dan `flutter test --no-pub` (seluruh test existing + test mobile baru lolos).

## Review Focus
1. **HP kompak `360×800` (layar tersempit Android ekonomis):** tidak boleh ada `RenderFlex overflow` di PIN Lock, POS Top Bar, kartu katalog 2 kolom, Cash Modal, Preview Bill, Laporan, maupun Pengaturan. (Dipin di Task 2, 3, 4, 5)
2. **Jendela Desktop/Web lebar-pendek (`1280×480`):** tidak boleh memicu `_PortraitRequiredGuard` karena `longestSide >= 960` dan bypass desktop. (Dipin di Task 1)
3. **HP diputar landscape (`844×390` pada platform non-desktop / Web emulator):** wajib menampilkan `_PortraitRequiredGuard` *"Putar HP ke Mode Portrait"*. (Dipin di Task 1)
4. **Staff role di HP portrait (`390×844`):** menu `≡` di `PosTopBar` tidak boleh menampilkan item `CMS Admin`, hanya `Riwayat Hari Ini` dan `Ganti User`. (Dipin di Task 2)
5. **Realme Pad Mini (`1340×800px @ 1.5x DPR = 893×533dp`):** wajib tetap terbaca sebagai tablet (`isPhone == false`) dengan *split-view* penuh dan `FittedBox` scaling unchanged. (Dipin di Task 1 & verifikasi regression test existing)

---

### Task 1: Core `ScreenLayout`, Android Native Orientation Lock, `main.dart`, & `app.dart` Guards

**Files:**
- Create: `lib/core/utils/screen_layout.dart`
- Modify: `android/app/src/main/AndroidManifest.xml:16`
- Modify: `android/app/src/main/kotlin/com/seporsi/seporsi_mini_pos/MainActivity.kt:1-30`
- Modify: `lib/main.dart:10-25`
- Modify: `lib/app.dart:138-255`
- Test: `test/core/screen_layout_test.dart`

**Interfaces:**
- Produces in `lib/core/utils/screen_layout.dart`:
  - `const double kPhoneMaxShortestSide = 500.0;`
  - `const double kPhoneMaxLongestSide = 960.0;`
  - `const double kCompactMobileBreakpoint = 600.0;`
  - `bool isPhoneViewport(Size size)`
  - `bool isCompactMobileWidth(double width)`
  - `bool isCompactMobileContext(BuildContext context)`
  - `bool isDesktopPlatformTarget(TargetPlatform platform, {required bool isWeb})`

- [ ] **Step 1: Write failing unit & widget tests in `test/core/screen_layout_test.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/utils/screen_layout.dart';

void main() {
  test('classifies phone, compact tablet, wide-short desktop, and tablet accurately', () {
    expect(isPhoneViewport(const Size(390, 844)), isTrue);
    expect(isPhoneViewport(const Size(360, 800)), isTrue);
    expect(isPhoneViewport(const Size(844, 390)), isTrue); // phone rotated landscape
    expect(isPhoneViewport(const Size(893, 533)), isFalse); // Realme Pad Mini
    expect(isPhoneViewport(const Size(768, 1024)), isFalse); // tablet portrait
    expect(isPhoneViewport(const Size(1280, 480)), isFalse); // wide-short desktop/web
    expect(isCompactMobileWidth(390), isTrue);
    expect(isCompactMobileWidth(599), isTrue);
    expect(isCompactMobileWidth(600), isFalse);
    expect(isDesktopPlatformTarget(TargetPlatform.windows, isWeb: false), isTrue);
    expect(isDesktopPlatformTarget(TargetPlatform.android, isWeb: false), isFalse);
    expect(isDesktopPlatformTarget(TargetPlatform.windows, isWeb: true), isFalse);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test --no-pub test/core/screen_layout_test.dart`
Expected: FAIL (`screen_layout.dart` not found).

- [ ] **Step 3: Implement `lib/core/utils/screen_layout.dart`, Android native orientation, `main.dart`, and `app.dart`**
  - Create `lib/core/utils/screen_layout.dart` with exact constants and pure helpers above.
  - Update `android/app/src/main/AndroidManifest.xml:16` from `sensorLandscape` to `unspecified`.
  - Update `MainActivity.kt` to override `onCreate(savedInstanceState: Bundle?)` before `super.onCreate`: set `requestedOrientation = if (resources.configuration.smallestScreenWidthDp < 500) ActivityInfo.SCREEN_ORIENTATION_PORTRAIT else ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE`.
  - Update `lib/main.dart`: on `!kIsWeb`, check `WidgetsBinding.instance.platformDispatcher.views`: if non-empty and `!physicalSize.isEmpty`, compute logical `Size(physicalSize.width / dpr, physicalSize.height / dpr)` and set `SystemChrome.setPreferredOrientations` to portrait for `isPhoneViewport(logicalSize)` or landscape otherwise.
  - Update `lib/app.dart`:
    - Add one-time post-frame orientation sync helper on mobile if `main.dart` fallback ran.
    - Compute `isDesktop = isDesktopPlatformTarget(defaultTargetPlatform, isWeb: kIsWeb)`, `isPhone = !isDesktop && isPhoneViewport(size)`, `isPortrait = size.height > size.width`.
    - If `!isPhone && isPortrait` -> return `_LandscapeRequiredGuard()`.
    - If `isPhone && !isPortrait` -> return `_PortraitRequiredGuard()` (*"Putar HP ke Mode Portrait"*).
    - If `isPhone && isPortrait` -> bypass `1180×700` `FittedBox` scaling and render `MediaQuery` with clamped `textScaler`.
    - Else (`!isPhone && !isPortrait`) -> keep exact existing tablet/desktop scaling logic.

- [ ] **Step 4: Add viewport guard widget tests to `test/core/screen_layout_test.dart`**
  - Verify `Size(844, 390)` (phone landscape, non-desktop via `debugDefaultTargetPlatformOverride = TargetPlatform.android`) shows `'Putar HP ke Mode Portrait'`.
  - Verify `Size(1280, 480)` (wide-short desktop/web) does NOT show `'Putar HP ke Mode Portrait'`.
  - Verify `Size(390, 844)` (phone portrait) renders `'Masukkan 6 Digit PIN'` without `_LandscapeRequiredGuard`.

- [ ] **Step 5: Run tests and verify**

Run: `flutter test --no-pub test/core/screen_layout_test.dart test/features/pin_lock_widget_test.dart`
Expected: ALL PASS (including existing Tablet Portrait `768×1024` guard and Realme Pad Mini `893×533` tests).

- [ ] **Step 6: Commit**

```bash
git add lib/core/utils/screen_layout.dart android/app/src/main/AndroidManifest.xml android/app/src/main/kotlin/com/seporsi/seporsi_mini_pos/MainActivity.kt lib/main.dart lib/app.dart test/core/screen_layout_test.dart
git commit -m "feat(responsive): add ScreenLayout phone portrait detection and orientation guards"
```

---

### Task 2: Mobile Portrait `PINLockScreen`, `PosTopBar`, `PosScreen`, `CatalogPanel`, & Cart Sheet (`M01` - `M03`)

**Files:**
- Modify: `lib/features/auth/pin_lock_screen.dart`
- Modify: `lib/features/pos/widgets/pos_top_bar.dart`
- Modify: `lib/features/pos/pos_screen.dart`
- Modify: `lib/features/pos/widgets/catalog_panel.dart`
- Modify: `lib/features/pos/widgets/cart_panel.dart`
- Test: `test/features/mobile_portrait_pos_test.dart`

**Interfaces:**
- Consumes: `isCompactMobileContext(BuildContext)` and `isCompactMobileWidth(double)` from `lib/core/utils/screen_layout.dart`.
- Produces:
  - Mobile `PosTopBar` compact header (`56dp`) with `Tutup Shift` / `Buka Shift` button and `≡` menu (`Key('mobile_pos_menu_btn')`) exposing `Riwayat Hari Ini`, `CMS Admin` (Admin only), and `Ganti User`.
  - Mobile `CatalogPanel` with full-width `OrderTypeToggle` (`Dine In` | `Online`), search bar, horizontal category chips, 2-column grid, and compact pagination.
  - Mobile `PosScreen` Sticky Bottom Cart Bar + `CartPanel` inside rounded (`24`) bottom sheet.

- [ ] **Step 1: Write failing mobile POS widget tests in `test/features/mobile_portrait_pos_test.dart`**
  - Test 1 (`390×844` Admin): Login `123456` on mobile PIN Lock -> verify compact Top Bar + `OrderTypeToggle` (`Dine In`/`Online`) + 2-column catalog + Sticky Cart Bar (`0 item di keranjang` / `Lihat Keranjang`) -> tap `Choco Muffin` -> open Cart Bottom Sheet -> verify item & `Cash`/`QRIS` buttons -> open `Key('mobile_pos_menu_btn')` -> verify `'Riwayat Hari Ini'`, `'CMS Admin'`, `'Ganti User'` appear with zero overflow.
  - Test 2 (`360×800` Staff): Login Staff PIN -> open `Key('mobile_pos_menu_btn')` -> verify `'CMS Admin'` is `findsNothing` while `'Riwayat Hari Ini'` and `'Ganti User'` exist, zero overflow.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test --no-pub test/features/mobile_portrait_pos_test.dart`
Expected: FAIL (overflow in `PosTopBar` / missing `Key('mobile_pos_menu_btn')`).

- [ ] **Step 3: Implement mobile portrait layouts for `M01` - `M03`**
  - `pin_lock_screen.dart`: when `isCompactMobileWidth(width)`, use compact horizontal padding (`16`), `SingleChildScrollView` fallback, `44×48` PIN slots with `8dp` gap, and `58dp` numpad keys.
  - `pos_top_bar.dart`: when `isCompactMobileWidth(screenWidth)`, render `56dp` compact row: left = compact `SeporsiLogo` + short user/shift label; right = compact Shift button (`Buka Shift` / `Tutup Shift`) + `IconButton`/`InkWell` (`Key('mobile_pos_menu_btn')`) opening a `PopupMenuButton` or bottom menu sheet with `Riwayat Hari Ini`, `CMS Admin` (only if `session.isAdmin`), and `Ganti User / Kunci PIN`.
  - `pos_screen.dart`: wrap opening-shift warning banner cleanly (`Column`/compact row) on mobile; update Sticky Bottom Cart Bar to show `N item di keranjang · Dine In/Online`, formatted total, and `Lihat Keranjang` button opening rounded-top (`24`) `showModalBottomSheet` with drag handle.
  - `catalog_panel.dart`: when `isCompactMobileWidth(width)`, render full-width `OrderTypeToggle` above search bar, keep horizontal category chips, enforce `crossAxisCount: 2` with tuned `childAspectRatio` and compact card padding (`10-12dp`), and render compact pagination controls (`<` `1/2` `>`).
  - `cart_panel.dart`: ensure header, item steppers, discount chips, and `Cash`/`QRIS` buttons fit cleanly inside `360dp` bottom sheet with zero overflow.

- [ ] **Step 4: Run tests to verify pass**

Run: `flutter test --no-pub test/features/mobile_portrait_pos_test.dart test/features/pin_lock_widget_test.dart`
Expected: ALL PASS with zero Flutter layout errors.

- [ ] **Step 5: Commit**

```bash
git add lib/features/auth/pin_lock_screen.dart lib/features/pos/widgets/pos_top_bar.dart lib/features/pos/pos_screen.dart lib/features/pos/widgets/catalog_panel.dart lib/features/pos/widgets/cart_panel.dart test/features/mobile_portrait_pos_test.dart
git commit -m "feat(pos): implement mobile portrait layout for PIN Lock, POS Kasir, and Cart Sheet"
```

---

### Task 3: Mobile Portrait Modals (`Cash`, `QRIS`, `Shift/Z-Report`, `TodayHistory`, `PreviewBill`: `M04` - `M07`)

**Files:**
- Modify: `lib/features/pos/widgets/cash_payment_modal.dart`
- Modify: `lib/features/pos/widgets/qris_payment_modal.dart`
- Modify: `lib/features/pos/widgets/shift_modals.dart`
- Modify: `lib/features/pos/widgets/today_history_modal.dart`
- Modify: `lib/features/pos/widgets/bill_preview_modal.dart`
- Test: `test/features/mobile_portrait_pos_test.dart`

**Interfaces:**
- Consumes: `isCompactMobileContext(BuildContext)` and `isCompactMobileWidth(double)`.
- Produces: Overflow-free mobile portrait presentation for all 5 POS modals at `360×800` and `390×844`.

- [ ] **Step 1: Add failing mobile modal flow test in `test/features/mobile_portrait_pos_test.dart`**
  - At `360×800`: Login Admin -> open Opening Shift modal -> confirm shift -> add item -> open Cart Sheet -> tap `Cash` -> tap `Uang Pas` -> tap `Konfirmasi & Selesai` -> tap `Preview Bill` -> verify `Simpan / Bagikan PNG` renders with zero overflow -> close -> open `Riwayat Hari Ini` -> verify invoice card renders cleanly -> open `Tutup Shift` -> complete blind closing -> verify Z-Report `Selesai` closes cleanly.

- [ ] **Step 2: Run test to verify it fails or exposes overflows**

Run: `flutter test --no-pub test/features/mobile_portrait_pos_test.dart`
Expected: FAIL or overflow on `360×800` dialogs.

- [ ] **Step 3: Implement mobile-compact modal layouts for `M04` - `M07`**
  - `cash_payment_modal.dart`: on `isCompactMobileWidth(screenWidth)`, use `insetPadding: const EdgeInsets.all(12)`, compact padding (`16`), 4-chip single-row quick cash (`Uang Pas`, `20rb`, `50rb`, `100rb`), stacked `SingleChildScrollView` + full-width `Konfirmasi & Selesai`.
  - `qris_payment_modal.dart`: compact `insetPadding: const EdgeInsets.all(12)`, responsive QR container `min(240.0, screenWidth - 88)`, scrollable body, full-width confirm button.
  - `shift_modals.dart`: compact `insetPadding: const EdgeInsets.all(12)`, `SingleChildScrollView` inside Opening, Blind Closing, and Z-Report dialogs, stacked action buttons / `Wrap` quick chips.
  - `today_history_modal.dart`: compact `insetPadding: const EdgeInsets.all(12)`, render mobile transaction list as clean 2-line cards (`invoiceNo` + `totalAmount` top; `time · orderType · paymentMethod · status` bottom) instead of cramped wide rows.
  - `bill_preview_modal.dart`: compact `insetPadding: const EdgeInsets.all(12)`, ensure `ReceiptBillView` scales cleanly inside mobile width (`FittedBox(fit: BoxFit.scaleDown)` when paper width exceeds dialog width) while preserving `RepaintBoundary` PNG export fidelity.

- [ ] **Step 4: Run tests to verify pass**

Run: `flutter test --no-pub test/features/mobile_portrait_pos_test.dart test/features/receipt_bill_widget_test.dart`
Expected: ALL PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/pos/widgets/cash_payment_modal.dart lib/features/pos/widgets/qris_payment_modal.dart lib/features/pos/widgets/shift_modals.dart lib/features/pos/widgets/today_history_modal.dart lib/features/pos/widgets/bill_preview_modal.dart test/features/mobile_portrait_pos_test.dart
git commit -m "feat(pos): adapt Cash, QRIS, Shift, History, and Bill Preview modals for mobile portrait"
```

---

### Task 4: Mobile Portrait `CmsShell` Drawer & CMS Pages (`Menu`, `Bundling`, `Diskon`, `Pengeluaran`, `User & PIN`: `M08` - `M12`, `M14`)

**Files:**
- Modify: `lib/features/cms/cms_shell.dart`
- Modify: `lib/features/cms/menu_page.dart`
- Modify: `lib/features/cms/bundling_page.dart`
- Modify: `lib/features/cms/discounts_page.dart`
- Modify: `lib/features/cms/expenses_page.dart`
- Modify: `lib/features/cms/users_page.dart`
- Test: `test/features/mobile_portrait_cms_test.dart`

**Interfaces:**
- Consumes: `isCompactMobileWidth(double)` and `isCompactMobileContext(BuildContext)`.
- Produces: Mobile card-list layouts with 100% parity to desktop actions across all 5 operational CMS pages plus polished mobile Drawer in `CmsShell`.

- [ ] **Step 1: Write failing mobile CMS widget test in `test/features/mobile_portrait_cms_test.dart`**
  - At `360×800`: Login Admin -> open mobile POS menu -> tap `CMS Admin` -> verify `MenuPage` (`Kategori & Menu`) renders mobile cards + `Kelola Kategori` + `+ Menu` -> open Drawer -> navigate sequentially to `Menu Bundling`, `Diskon`, `Pengeluaran`, and `User & PIN` -> verify each renders key headings/cards with zero `RenderFlex overflow`.

- [ ] **Step 2: Run test to verify it fails or exposes overflows**

Run: `flutter test --no-pub test/features/mobile_portrait_cms_test.dart`
Expected: FAIL / overflow on `360×800`.

- [ ] **Step 3: Implement mobile portrait layouts for `M08` - `M12` & `M14`**
  - `cms_shell.dart`: keep `Drawer` at `width < 1024`; ensure Drawer width (`286dp`) and `AppBar` title/padding fit `360dp` cleanly and expose `Kembali ke Kasir` & `Ganti User`.
  - `menu_page.dart`: on `isCompactMobileWidth`, stack header actions (`Kelola Kategori` + `+ Menu`), keep search + horizontal category chips, render products as vertical cards (name, category, stock pill, `Dine In` & `Online` prices, active `Switch`, `Edit` button); ensure editor dialogs use compact `insetPadding` and 1-column form layout.
  - `bundling_page.dart`: on `isCompactMobileWidth`, stack header + `+ Bundling`, render bundles as full-width vertical cards (name, savings pill, components list, Dine In/Online prices, effective stock, active `Switch`, `Edit` button).
  - `discounts_page.dart`: on `isCompactMobileWidth`, render discounts as full-width vertical cards (name, value, active `Switch`, role badge `Staff & Admin` / `Khusus Admin`, `Edit` & `Hapus`).
  - `expenses_page.dart`: on `isCompactMobileWidth`, keep both KPI cards (`Hari Ini` & `Bulan Ini`) in compact 2-column row, horizontal category filter chips, `+ Catat` action, and vertical expense cards with `Edit`/`Hapus`.
  - `users_page.dart`: on `isCompactMobileWidth`, render compact PIN lockout info banner + vertical user cards (avatar, name, role, status pill, active `Switch`, `Edit / Ubah PIN` button opening existing `_UserEditorDialog`).

- [ ] **Step 4: Run tests to verify pass**

Run: `flutter test --no-pub test/features/mobile_portrait_cms_test.dart`
Expected: ALL PASS with zero overflow at `360×800`.

- [ ] **Step 5: Commit**

```bash
git add lib/features/cms/cms_shell.dart lib/features/cms/menu_page.dart lib/features/cms/bundling_page.dart lib/features/cms/discounts_page.dart lib/features/cms/expenses_page.dart lib/features/cms/users_page.dart test/features/mobile_portrait_cms_test.dart
git commit -m "feat(cms): implement mobile portrait card layouts for Drawer, Menu, Bundling, Discounts, Expenses, and Users"
```

---

### Task 5: Mobile Portrait `Laporan Keuangan` (Card-List) & `Pengaturan` + 2-Tab `Template Struk` (`M13`, `M15`, `M16`) + Full Verification

**Files:**
- Modify: `lib/features/cms/reports_page.dart`
- Modify: `lib/features/cms/settings_page.dart`
- Test: `test/features/mobile_portrait_cms_test.dart`

**Interfaces:**
- Consumes: `isCompactMobileWidth(double)` and `isCompactMobileContext(BuildContext)`.
- Produces: Mobile card-list transactions & shift history on `ReportsPage`, overflow-free `SettingsPage` tiles, and 2-tab switcher (`Pengaturan` | `Live Preview Bill`) inside `_BillTemplateSettingsDialog` when `width < 760`.

- [ ] **Step 1: Add failing tests for mobile Reports, Settings, and 2-Tab Bill Template in `test/features/mobile_portrait_cms_test.dart`**
  - At `360×800`: Navigate via Drawer to `Laporan Keuangan` -> verify KPI cards (`Total Pemasukan`, `Total Pengeluaran`, `Selisih Bersih`), `Export CSV`, mobile transaction card list, and mobile shift history card list render with zero overflow -> navigate to `Pengaturan` -> verify all 3 section cards render cleanly -> tap `Atur Bill` -> verify 2-tab switcher (`Pengaturan` and `Live Preview Bill`) switches cleanly between form and receipt preview without overflow.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test --no-pub test/features/mobile_portrait_cms_test.dart`
Expected: FAIL (missing 2-tab switcher / table overflow in Reports/Settings on `360×800`).

- [ ] **Step 3: Implement mobile portrait layouts for `M13`, `M15`, & `M16`**
  - `reports_page.dart`: on `isCompactMobileWidth`:
    - Horizontal scrollable date filter pills + compact `Export CSV` header action.
    - 2-column KPI (`Total Pemasukan`, `Total Pengeluaran`) + full-width `Selisih Bersih` card.
    - Stacked 1-column payment & order-type breakdown cards.
    - Render `Riwayat Transaksi` and `Riwayat Shift Kasir` as tappable vertical mobile cards (preserving tap-to-view detail / Void / Z-Report).
  - `settings_page.dart`:
    - On `isCompactMobileWidth`, tighten page padding (`14-16dp`) and make `_SettingsActionTile` gracefully adapt at `360dp` (compact icon/button sizing or clean bottom-aligned action button on narrow widths so no text wraps into 1-word columns or overflows).
    - In `_BillTemplateSettingsDialog`: when `MediaQuery.sizeOf(context).width < 760`, replace side-by-side split-view with a 2-tab segmented switcher (`Pengaturan` | `Live Preview Bill`), preserving form state across tab switches and keeping `Batal` + `Simpan Template Bill` pinned at the modal footer.

- [ ] **Step 4: Run full analysis & entire test suite**

Run: `dart analyze`
Expected: `No issues found!`

Run: `flutter test --no-pub`
Expected: ALL tests pass (42 existing + all new mobile portrait unit & widget tests, zero warnings/overflows).

- [ ] **Step 5: Commit**

```bash
git add lib/features/cms/reports_page.dart lib/features/cms/settings_page.dart test/features/mobile_portrait_cms_test.dart
git commit -m "feat(cms): add mobile portrait card-list Reports, compact Settings, and 2-tab Bill Template"
```
