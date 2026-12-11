# Rencana Implementasi: Save Order (Open Bill) - SakuPOS

> **Dokumen Desain:** [2026-12-11-save-order-open-bill-design.md](./2026-12-11-save-order-open-bill-design.md)
> **Target Repo:** `harismuda/sakupos` (lalu cherry-pick ke `sakupos-pro`)

## Task 1: Skema Database Drift `v5` (`saved_orders` & `saved_order_items`)
- **File:** `lib/data/db/tables.dart`, `lib/data/db/app_database.dart`
- Tambahkan tabel `SavedOrders`:
  - `id` (autoIncrement), `label` (text), `orderType` (text: `'dine_in' | 'online'`), `discountType` (text), `discountValue` (integer), `discountPresetName` (text, default `''`), `userId` (integer), `cashierName` (text), `createdAt` (dateTime), `updatedAt` (dateTime).
- Tambahkan tabel `SavedOrderItems`:
  - `id` (autoIncrement), `savedOrderId` (integer, references `SavedOrders.id` onDelete cascade), `itemType` (text: `'product' | 'bundle'`), `refId` (integer), `itemName` (text), `unitPrice` (integer), `qty` (integer).
- Naikkan `schemaVersion => 5` di `AppDatabase` dan tambahkan migrasi `if (from < 5) { await m.createTable(savedOrders); await m.createTable(savedOrderItems); }`.
- Jalankan `dart run build_runner build --delete-conflicting-outputs`.

## Task 2: `SavedOrderRepository` & Integrasi Checkout
- **File baru:** `lib/data/repositories/saved_order_repository.dart`
- **File terkait:** `lib/data/repositories/pos_repository.dart`
- Implementasikan `SavedOrderRepository`:
  - `watchSavedOrders()` -> stream daftar pesanan tersimpan beserta item & totalnya, urut terbaru.
  - `saveOrUpdateOrder(...)` -> simpan pesanan baru (auto-label `Pesanan #N` jika kosong) atau perbarui pesanan yang sedang diedit (`savedOrderId != null`).
  - `deleteSavedOrder(int id)` -> hapus pesanan tersimpan.
- Pada `PosRepository.checkout(...)`: tambahkan parameter opsional `int? savedOrderId` dan hapus baris `saved_orders` tersebut di dalam transaksi SQLite yang sama saat pembayaran sukses.

## Task 3: State & Aksi di `PosController`
- **File:** `lib/features/pos/pos_controller.dart`
- Tambahkan `int? activeSavedOrderId` dan `String? activeSavedOrderLabel` pada `PosState` (beserta `clearActiveSavedOrder` di `copyWith`).
- Tambahkan method:
  - `saveCurrentOrder({String? label})` -> memanggil `SavedOrderRepository.saveOrUpdateOrder`, lalu `clearCart()`.
  - `loadSavedOrder(SavedOrderWithItems order)` -> mengisi `items`, `orderType`, `discount`, serta `activeSavedOrderId` & `activeSavedOrderLabel` (lookup komponen stok terbaru dari katalog).
- Pastikan `clearCart()` mereset `activeSavedOrderId` & `activeSavedOrderLabel`.

## Task 4: UI Kasir (`CartPanel`, `PosTopBar`, & `SavedOrdersModal`)
- **File baru:** `lib/features/pos/widgets/saved_orders_modal.dart`
- **File terkait:** `lib/features/pos/widgets/cart_panel.dart`, `lib/features/pos/widgets/pos_top_bar.dart`, `lib/features/pos/widgets/shift_modals.dart`
- **`CartPanel`:**
  - Tampilkan chip kecil jika sedang mengedit pesanan tersimpan (mis. `Mengedit: Meja 3`).
  - Tambahkan tombol **`Simpan`** di sebelah tombol `Bayar` (atau `Update` jika `activeSavedOrderId != null`). Menekan `Simpan` membuka dialog 1 input opsional **"Nama Pelanggan / No. Meja (Opsional)"**.
- **`PosTopBar`:**
  - Tambahkan tombol/badge **`Tersimpan (N)`** di bar atas Tablet/Desktop dan di menu HP Portrait.
- **`SavedOrdersModal`:**
  - Daftar pesanan tersimpan (label, waktu, jumlah item, total, badge `Dine In`/`Online`), responsif di `360x800` HP Portrait dan Tablet Landscape.
  - Aksi **Buka** (konfirmasi jika keranjang saat ini tidak kosong) dan **Hapus** (dengan `ConfirmDialog`).
- **`ShiftModals` (Tutup Shift):**
  - Tampilkan info ringan jika masih ada `N` pesanan tersimpan (tidak memblokir tutup shift).

## Task 5: Pengujian & Verifikasi
- **File baru:** `test/data/saved_order_repository_test.dart`
  - Uji simpan, auto-label `Pesanan #1`, update, hapus, dan auto-hapus saat checkout lunas (pastikan stok tidak berubah saat save, dan baru terpotong saat checkout).
- Jalankan `flutter analyze --no-pub` (harus `No issues found!`) dan `flutter test --no-pub` (semua test lulus).
