# Desain Fitur Save Order (Open Bill) - SakuPOS

## Ringkasan
Menambahkan fitur **Save Order (Open Bill)** pada layar POS agar kasir dapat menyimpan pesanan pelanggan tanpa langsung melakukan pembayaran, lalu memanggil kembali (*recall*) untuk menambah/mengubah item atau menyelesaikan pembayaran (`Cash` / `QRIS`) nanti.

## Keputusan Desain
1. **Penyimpanan Terpisah (`schemaVersion = 5`):**
   - Menambahkan tabel `saved_orders` (`id`, `label`, `orderType`, `discountType`, `discountValue`, `discountPresetName`, `userId`, `cashierName`, `createdAt`, `updatedAt`) dan `saved_order_items` (`id`, `savedOrderId`, `itemType`, `refId`, `itemName`, `unitPrice`, `qty`) di Drift SQLite.
   - Terpisah penuh dari tabel `transactions` agar omzet, Z-Report tutup shift, dan riwayat transaksi tidak pernah tercampur pesanan yang belum lunas.
2. **Stok Dipotong Setelah Bayar:**
   - Menyimpan pesanan **tidak** memotong stok menu maupun komponen bundling.
   - Stok tetap dicek & dipotong secara atomik saat pesanan dipanggil kembali dan dibayar lunas (`checkout`).
3. **Identitas Pesanan Fleksibel:**
   - Saat menekan **Simpan**, muncul dialog singkat 1 kolom: **"Nama Pelanggan / No. Meja (Opsional)"**.
   - Jika dikosongkan, sistem otomatis memberi label `Pesanan #1`, `Pesanan #2`, dst.
4. **Tanpa Cetak Saat Save:**
   - Menyimpan pesanan tidak memicu cetak printer thermal atau preview struk. Struk tetap dicetak seperti biasa setelah pembayaran lunas.
5. **Alur Kasir & Responsif (HP Portrait + Tablet/Desktop):**
   - **Tombol `Simpan`** di `CartPanel` (di sebelah tombol `Bayar`): menyimpan keranjang aktif ke `saved_orders` lalu mengosongkan keranjang (atau memperbarui jika sedang mengedit pesanan tersimpan yang dipanggil).
   - **Tombol/Badge `Tersimpan (N)`** di `PosTopBar` (dan menu HP Portrait): membuka daftar pesanan tersimpan beserta total, jumlah item, label meja/customer, dan waktu.
   - **Aksi pada daftar Tersimpan:**
     - **Buka / Edit:** memuat item & diskon ke keranjang aktif (jika keranjang sekarang sedang terisi, tampilkan konfirmasi singkat) sehingga kasir bisa tambah/kurang item atau langsung tekan `Bayar`.
     - **Hapus / Batal:** menghapus pesanan tersimpan dengan konfirmasi (aman karena stok belum dipotong).
   - **Auto-hapus saat Lunas:** ketika pesanan tersimpan berhasil dibayar lewat `Cash` atau `QRIS`, barisnya di `saved_orders` otomatis dihapus dalam transaksi yang sama.
6. **Aturan Tutup Shift:**
   - Jika masih ada pesanan tersimpan saat kasir menutup shift, tampilkan pengingat ringan jumlah pesanan tersimpan (tanpa memblokir tutup shift, karena belum ada uang masuk).
