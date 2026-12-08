# Design Document: Dukungan Layar HP Android - Mode Portrait Responsif (Issue #12)

- **Tanggal:** 2026-12-08
- **Issue GitHub:** [#12 - Dukungan Layar HP Android (Mode Portrait Responsif)](https://github.com/harismuda/sakupos/issues/12)
- **Referensi Desain Penpot:** File `SakuPOS` -> Halaman `04 · Mobile Portrait Flows (HP 390×844)` (16 board: `M01` - `M16`)
- **Status:** Draft untuk persetujuan sebelum `writing-plans`

---

## 1. Tujuan & Alasan (Intent & Why)

Sebagian besar calon pengguna UMKM baru di Indonesia pertama kali mencoba aplikasi kasir langsung di **HP Android (mode portrait)** sebelum berinvestasi pada tablet khusus meja kasir. Saat ini SakuPOS mengunci orientasi aplikasi ke *landscape* di `lib/main.dart` dan memblokir layar *portrait* lewat `_LandscapeRequiredGuard` di `lib/app.dart`, sehingga pengguna HP baru tidak bisa langsung memakai aplikasi.

Fitur ini membuka dukungan penuh layar HP *portrait* (`360-450dp`) di seluruh alur POS dan CMS sambil **mempertahankan 100% pengalaman tablet/desktop *landscape*** yang sudah berjalan di toko UMKM aktif.

---

## 2. Goals, Non-Goals, & Anti-Goals

### Goals
- Pengguna HP Android (`shortestSide < 500dp`) langsung masuk ke mode **portrait** yang lega, satu tangan, bebas `RenderFlex overflow`, dan konsisten dengan 16 board Penpot (`M01` - `M16`).
- Semua fitur inti POS (PIN Lock, Opening/Blind Closing Shift + Z-Report, Dual Pricing Dine In/Online, Katalog + Search + Bundling, Keranjang + Diskon, Cash & QRIS, Offline Preview Bill PNG, Riwayat Hari Ini + Void Admin) dan seluruh 7 modul CMS berjalan mulus di layar HP portrait (`360×800` dan `390×844`).
- Perangkat tablet (`shortestSide >= 500dp`, termasuk Realme Pad Mini `893×533dp`) dan desktop **tetap terkunci di mode landscape** dengan layout *split-view* serta scaling adaptif yang persis sama seperti sebelumnya.

### Non-Goals
- Tidak mengubah skema SQLite (tetap Drift schema v4), logika bisnis checkout/shift/void, maupun state Riverpod.
- Tidak membuat halaman onboarding awal (#13) atau integrasi printer thermal Bluetooth (#14) di scope ini.
- Tidak menyediakan mode *landscape* khusus HP; HP berfokus pada *portrait*, sedangkan tablet berfokus pada *landscape*.

### Anti-Goals (Kegagalan Walau Secara Teknis Berjalan)
- **Realme Pad Mini (`1340×800px @ 1.5x DPR = 893×533dp`) terbaca sebagai HP** dan kehilangan tampilan *split-view* tablet.
- **Ada `RenderFlex overflow` atau teks/tombol terpotong** di lebar `360dp` (HP Android ekonomis) atau `390dp` (HP standar).
- **Bottom Navigation Bar menumpuk di bawah Sticky Cart Bar** di layar POS HP sehingga rawan salah ketuk saat antre.
- **Tabel 6-8 kolom di CMS memaksa scroll horizontal kecil** yang menyulitkan pemilik UMKM membaca laporan di HP.

---

## 3. Batasan & Invarian (Constraints)

1. **Kompatibilitas UMKM Live (Wajib Terjaga):**
   - Tidak mengubah `applicationId`, nama file database `seporsi_mini_pos.sqlite`, atau behavior tablet existing.
   - Semua test yang ada saat ini (42 test termasuk test Realme Pad Mini `893×533dp` dan test Desktop/Tablet `1280×800`) wajib tetap hijau; test `Portrait orientation is blocked` disesuaikan agar memverifikasi **tablet portrait (`768×1024`) tetap diblokir** sementara **HP portrait (`390×844` dan `360×800`) diizinkan dan merender UI lengkap tanpa overflow**.
2. **Batas Deteksi HP vs Tablet (`shortestSide < 500.0`):**
   - HP Android/iOS modern memiliki `shortestSide` di kisaran `360dp - 450dp`.
   - Tablet mini 8-8.7 inci seperti Realme Pad Mini memiliki `shortestSide = 533dp` (`>= 500dp`).
   - Maka batas **`kPhoneMaxShortestSide = 500.0`** dipilih agar seluruh HP masuk mode *phone portrait*, sedangkan Realme Pad Mini dan semua tablet/desktop tetap di mode *tablet/desktop landscape*.
3. **Target Sentuh & Tipografi:**
   - Pertahankan target sentuh minimal `>= 44dp` untuk tombol aksi utama, warna token `AppColors`, font `Poppins`, dan nilai uang `int` Rupiah.

---

## 4. Pendekatan yang Dipertimbangkan (Approaches)

### Pendekatan 1 - Responsive Adaptive dalam Widget Existing *(Dipilih)*
- Menambahkan satu utilitas terpusat `ScreenLayout` (`lib/core/utils/screen_layout.dart`) untuk klasifikasi perangkat (`isPhone`, `isCompactMobile`, `isTabletOrDesktop`).
- Menyesuaikan `main.dart` dan `app.dart` berdasarkan `shortestSide < 500dp`.
- Menambahkan cabang layout kompak (`isCompactMobile = width < 600`) langsung di dalam widget POS, Modal, dan CMS yang sudah ada, memanfaatkan hook `LayoutBuilder`/`MediaQuery` yang sebagian besar sudah tersedia.
- **Alasan dipilih:** Nol duplikasi state Riverpod, logika checkout, maupun routing `GoRouter`; perawatan jangka panjang sangat mudah saat masuk Issue #13 & #14.

### Pendekatan 2 - Screen Terpisah Khusus Mobile *(Ditolak)*
- Membuat duplikat screen terpisah (`MobilePosScreen`, `MobileCmsPages`) dan memisahkan cabang rute di `GoRouter`.
- **Alasan ditolak:** Menggandakan kode event handler, modal, dan form CMS sehingga setiap fitur baru harus dikerjakan dua kali dan rentan inkonsistensi.

---

## 5. Keputusan Desain Detail (Sesuai Penpot `M01` - `M16`)

### 5.1 Deteksi Perangkat, Orientasi, & Guard (`ScreenLayout`, `AndroidManifest.xml`, `MainActivity.kt`, `main.dart`, `app.dart`)
- Buat helper `lib/core/utils/screen_layout.dart`:
  - `const double kPhoneMaxShortestSide = 500.0;`
  - `const double kPhoneMaxLongestSide = 960.0;`
  - `const double kCompactMobileBreakpoint = 600.0;`
  - `bool isPhoneViewport(Size size) => size.shortestSide < kPhoneMaxShortestSide && size.longestSide < kPhoneMaxLongestSide;` *(Keputusan teknis: syarat `longestSide < 960` memastikan jendela desktop/web yang lebar namun pendek seperti `1280×480` tidak salah terbaca sebagai HP, sementara HP landscape nyata `844×390` tetap terdeteksi sebagai HP.)*
  - `bool isCompactMobileWidth(double width) => width < kCompactMobileBreakpoint;`
- **Android Native Startup (`android/app/src/main/AndroidManifest.xml` & `MainActivity.kt`) *(Keputusan teknis)*:**
  - Ubah `android:screenOrientation="sensorLandscape"` di `AndroidManifest.xml` menjadi `android:screenOrientation="unspecified"`.
  - Di `MainActivity.onCreate()`, kunci orientasi secara native sejak cold-start menggunakan `resources.configuration.smallestScreenWidthDp`:
    - Jika `< 500` (HP): `requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT`.
    - Jika `>= 500` (Tablet, termasuk Realme Pad Mini `533dp`): `requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE`.
  - Hasilnya: nol kedipan rotasi (*orientation flash*) saat startup baik di tablet live maupun di HP.
- **`lib/main.dart` & `lib/app.dart`:**
  - Di `main.dart` (Non-Web): baca `PlatformDispatcher.instance.views.first` (`physicalSize / devicePixelRatio`). Jika ukuran tersedia, sinkronkan `SystemChrome.setPreferredOrientations` (HP -> `portraitUp`/`portraitDown`, Tablet -> `landscapeLeft`/`landscapeRight`). Jika `views` kosong / `physicalSize.isEmpty`, `app.dart` mengevaluasi ulang pada frame pertama dan memanggil `SystemChrome.setPreferredOrientations` satu kali sesuai kategori perangkat.
  - Di `app.dart`:
    - `final isDesktopPlatform = !kIsWeb && (defaultTargetPlatform == TargetPlatform.windows || defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.linux);`
    - `final isPhone = !isDesktopPlatform && isPhoneViewport(size);`
    - `final isPortrait = size.height > size.width;`
    - Jika `!isPhone && isPortrait` (Tablet dalam mode portrait): tampilkan `_LandscapeRequiredGuard()` seperti sebelumnya.
    - Jika `isPhone && !isPortrait` (HP diputar landscape, mis. di Web mobile emulator): tampilkan `_PortraitRequiredGuard()` (pesan ramah *"Putar HP ke Mode Portrait"* dengan styling identik `_LandscapeRequiredGuard`).
    - Jika `isPhone && isPortrait`: **bypass** scaling `1180×700` `FittedBox`, langsung render `MediaQuery` dengan `textScaler` ter-clamp (`0.85..1.05`) agar ukuran elemen 1:1 natural di layar HP.
    - Jika `!isPhone && !isPortrait` (Tablet/Desktop landscape): pertahankan blok scaling `1180×700` `FittedBox` **tanpa perubahan sedikit pun**.

### 5.2 PIN Lock Screen (`M01`)
- File: `lib/features/auth/pin_lock_screen.dart`
- Saat `isCompactMobile`:
  - Layout vertikal full-height tanpa card margin berlebihan (latar bersih `#FFFFFF` atau padding tipis `16-20px`) dengan `SingleChildScrollView` cadangan agar aman di HP layar pendek (`360×640`).
  - Logo SakuPOS + `Mini POS & CMS` + prompt + 6 slot PIN (`44×48dp`, gap `8dp`) di bagian atas, numpad 4×3 (`height ~56-62dp`) di bagian bawah.

### 5.3 POS Kasir, Top Bar, Katalog, & Keranjang (`M02` - `M03`)
- **Top Bar (`lib/features/pos/widgets/pos_top_bar.dart`) saat `isCompactMobile`:**
  - Baris kompak `56dp`: Kiri = Logo SakuPOS kompak + subteks singkat `Nama · Shift #N` (atau `Belum Buka Shift`); Kanan = tombol **`Buka Shift` / `Tutup Shift`** kompak + tombol ikon menu **`≡`** (`PopupMenuButton` atau `BottomSheet` menu berisi: `Riwayat Hari Ini`, `CMS Admin` *(khusus role Admin)*, dan `Ganti User / Kunci PIN`).
  - Segmented **`Dine In | Online`** dipindahkan keluar dari Top Bar ke baris atas di dalam `PosScreen` / `CatalogPanel` (full-width) khusus saat `isCompactMobile`.
- **Opening Shift Warning Banner (`pos_screen.dart`):**
  - Saat `isCompactMobile`, susun pesan + tombol `Buka Shift Sekarang` secara ringkas (`Wrap` atau vertikal kompak) agar tidak overflow di `360dp`.
- **Katalog (`lib/features/pos/widgets/catalog_panel.dart`) saat `isCompactMobile`:**
  - Urutan atas ke bawah: Full-width `Dine In | Online` toggle -> Search box -> Horizontal scrollable category chips -> **Grid 2 kolom** (`crossAxisCount: 2`, aspect ratio kompak untuk kartu produk & bundling agar `Hemat Rp`, badge `1x`, harga, dan `Stok` terbaca rapi) -> Pagination bar kompak (`< 1 / 2 >`).
- **Sticky Bottom Cart Bar & Cart Bottom Sheet (`pos_screen.dart` & `cart_panel.dart`):**
  - Sticky Cart Bar di bawah layar menampilkan jumlah item + mode pesanan + Total Bayar di kiri, dan tombol espresso `Lihat Keranjang` di kanan.
  - Mengetuknya membuka `CartPanel` di `showModalBottomSheet` (`height: 85-88%`, `borderRadius` atas `24`, drag handle, item + stepper `- qty +`, chip diskon horizontal, subtotal/total, dan tombol `Cash` + `QRIS` berdampingan full-width).

### 5.4 Modal Pembayaran, Shift, Riwayat, & Preview Bill (`M04` - `M07`)
- **Cash Payment Modal (`cash_payment_modal.dart`, `M04`):**
  - Sudah memiliki `isWide = screenWidth >= 760`. Di `isCompactMobile`, pastikan menggunakan `Dialog(insetPadding: EdgeInsets.all(12))` (atau full-height sheet style) dengan ringkasan kompak di atas (`Total Tagihan`, `Uang Diterima`, `Kembalian`), 4 chip pecahan cepat 1 baris, numpad 4×3 besar, dan tombol `Konfirmasi & Selesai` full-width di bawah tanpa scroll yang canggung.
- **QRIS Payment Modal (`qris_payment_modal.dart`, `M06`):**
  - `insetPadding` kompak, ukuran kotak QR adaptif (`min(240, width - 88)`), tombol `Konfirmasi Pembayaran Diterima` full-width.
- **Shift Modals (`shift_modals.dart`, `M07`) & Today History Modal (`today_history_modal.dart`):**
  - `insetPadding: EdgeInsets.all(12)`, konten dibungkus `SingleChildScrollView`, daftar nota pada `TodayHistoryModal` berbentuk kartu ringkas 2 baris (No. Nota + Total di atas; Waktu + Mode + Metode + Status di bawah) agar nol overflow di `360dp`.
- **Preview Bill Modal (`bill_preview_modal.dart`, `M05`):**
  - `insetPadding: EdgeInsets.all(12)`, kertas struk 58mm/80mm diskalakan pas dalam lebar layar HP (`FittedBox` / `ConstrainedBox`), tombol `Tutup` & `Simpan / Bagikan PNG` tetap sejajar di bawah.

### 5.5 CMS Shell & Seluruh 7 Modul CMS (`M08` - `M16`)
- **`CmsShell` (`lib/features/cms/cms_shell.dart`, `M08`):**
  - Sudah memiliki `AppBar` + `Drawer` saat `width < 1024`. Pastikan Drawer menampilkan header SakuPOS + badge `CMS Admin`, kartu profil user, 7 menu CMS, tombol `Kembali ke Kasir`, dan tombol `Ganti User` (serta aksi cepat header bila relevan).
- **Semua halaman CMS saat `isCompactMobile` (`width < 600`) *(Keputusan teknis: 100% paritas fitur & aksi dengan repository/desktop yang sudah ada, tanpa menambah operasi hard-delete baru)*:**
  - **`M09` Kategori & Menu (`menu_page.dart`):** Search + horizontal category pills + tombol **`Kelola Kategori`** & **`+ Menu`** kompak; daftar produk tampil sebagai **kartu vertikal** (Nama, Kategori, Badge Stok, baris Harga Dine In & Online, `Switch` Aktif/Nonaktif, dan tombol `Edit`). Form tambah/edit menu & kelola kategori di dialog/sheet bertumpuk 1 kolom.
  - **`M10` Menu Bundling (`bundling_page.dart`):** Kartu bundling 1 kolom penuh (nama, badge hemat, daftar komponen, harga Dine In/Online, stok efektif, `Switch` Aktif/Nonaktif, dan tombol `Edit`).
  - **`M11` Diskon (`discounts_page.dart`):** Kartu diskon 1 kolom penuh (nama, potongan, switch aktif, badge role `Staff & Admin` / `Khusus Admin`, tombol `Edit` & `Hapus`).
  - **`M12` Pengeluaran (`expenses_page.dart`):** 2 kartu KPI ringkas (`Hari Ini` & `Bulan Ini`) + filter kategori horizontal + tombol `+ Catat` + list kartu pengeluaran vertikal (keterangan, kategori & tanggal, nominal merah, serta aksi `Edit`/`Hapus`).
  - **`M13` Laporan Keuangan (`reports_page.dart`):** Filter tanggal horizontal scrollable + tombol `Export CSV`, KPI `Pemasukan` & `Pengeluaran` 2 kolom + `Selisih Bersih` full-width, breakdown Cash/QRIS & Dine In/Online bertumpuk 1 kolom, serta **`Riwayat Transaksi` dan `Riwayat Shift Kasir` dirender sebagai daftar kartu vertikal** (bukan tabel 7-8 kolom!) yang tetap bisa diketuk untuk detail / Void / Z-Report.
  - **`M14` User & PIN (`users_page.dart`):** Banner ringkas info proteksi lockout PIN 6 digit + kartu akun vertikal (avatar, nama, role, status, `Switch` Aktif/Nonaktif, dan tombol `Edit / Ubah PIN` yang membuka `_UserEditorDialog` existing).
  - **`M15` Pengaturan (`settings_page.dart`):** Pertahankan 3 grup card (`IDENTITAS & TAMPILAN`, `PEMBAYARAN & DATA LOKAL`, `APLIKASI & BANTUAN`); saat `isCompactMobile`, susun `_SettingsActionTile` lebih ringkas (padding `14px`, tombol aksi ramping atau wrap ke baris bawah bila judul panjang) agar nol overflow di `360dp`.
  - **`M16` Modal Template Struk & Live Preview (`settings_page.dart`):** Saat `width < 760`, ubah layout *split-view* kiri-kanan menjadi **2-Tab Switcher (`Pengaturan` | `Live Preview Bill`)** dengan tombol `Simpan Template Bill` tetap menempel di footer modal.

---

## 6. Yang Diserahkan ke Implementer (Left to the Builder)

- Penamaan helper privat di dalam tiap file halaman CMS (misalnya `_MobileTransactionCard`, `_MobileShiftCard`, `_MobileMenuCard`).
- Penyesuaian angka detail spacing/padding kecil (`12px` vs `14px`, `childAspectRatio` kartu katalog) selama bebas overflow di `360×800` dan `390×844` serta mematuhi target sentuh `>= 44dp`.
- Pengurutan implementasi commit/step dalam `writing-plans` dan cakupan widget test tambahan untuk layar mobile portrait.

---

## 7. Kriteria Verifikasi

1. `dart analyze`: **0 issues**.
2. `flutter test --no-pub`: seluruh 42+ test existing tetap hijau **ditambah** widget test baru untuk HP Portrait (`390×844` & `360×800`) yang mencakup:
   - PIN Lock -> Login Admin -> Buka Shift -> POS 2 kolom -> Tambah ke Keranjang -> Bottom Sheet Keranjang -> Bayar Cash -> Preview Bill.
   - Navigasi CMS Mobile Drawer -> Laporan Keuangan (card list) -> Pengaturan -> Template Struk 2-Tab.
   - Tablet Portrait (`768×1024`) tetap menampilkan `_LandscapeRequiredGuard`, dan Realme Pad Mini (`893×533` landscape) tetap merender *split-view* tablet secara identik.
