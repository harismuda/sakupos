# Changelog SakuPOS

Semua perubahan penting untuk pengguna SakuPOS dicatat di file ini.

## [1.6.0] - 2026-12-18
- **Catatan per Item Pesanan:** Tambah catatan khusus per menu (seperti *Less Sugar*, *No Ice*, *Es Dipisah*, *Pedas*) yang tersimpan di Open Bill, tampil di Preview Bill, dan ikut tercetak di printer thermal 58mm/80mm.
- **Wajib Selesaikan Open Bill sebelum Tutup Shift:** Kasir tidak bisa menutup shift selama masih ada transaksi gantung (Open Bill), dilengkapi tombol cepat ke Daftar Meja.
- **Pengingat Backup `.sqlite` Berkala:** Pengingat otomatis untuk Admin agar rutin menyimpan salinan database `.sqlite`, lengkap dengan tombol *Nanti* (tunda 3 hari) dan toggle aktif/nonaktif di CMS -> Pengaturan.

## [1.5.1] - 2026-12-13
- Perbaikan jarak aman navbar atas di Android agar tidak bentrok dengan status bar.
- Perbaikan jarak kosong berlebih di atas kartu Daftar Meja dan Pesanan Tersimpan.

## [1.5.0] - 2026-12-13
- **Manajemen Meja & Daftar Meja:** Kelola meja di CMS dan pilih meja langsung setelah login PIN, terhubung otomatis dengan Open Bill, Order Online, dan Take Away.
- **Wajib Buka Shift:** Menahan pembuatan pesanan baru sebelum kasir membuka shift dan mencatat modal awal.
- **Laporan Setoran & Laci Kasir:** Ringkasan setoran tunai vs selisih laci kasir di Laporan, export CSV riwayat shift, dan cetak Z-Report ke printer thermal.
- **Penyempurnaan UI Kasir:** Katalog 3x3 lebih lega, tombol batal pesanan dengan konfirmasi, dan perbaikan form Onboarding saat keyboard HP/tablet muncul.
