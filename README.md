# SakuPOS - Mini POS & CMS Offline untuk UMKM

Aplikasi kasir (**Point of Sale**) & manajemen toko (**CMS**) yang dirancang **100% offline-first** menggunakan Flutter & SQLite lokal (Drift). Cocok untuk kedai kopi, warung makan, bakery, maupun toko UMKM yang membutuhkan kasir cepat tanpa ketergantungan internet atau biaya langganan bulanan.

## Preview Aplikasi

| Layar Kunci PIN (Kasir & Admin) | Kasir Split-View (Dual Pricing, Bundling & Shift) |
| :---: | :---: |
| ![Layar PIN Lock SakuPOS](docs/screenshots/01_pin_lock.png) | ![Kasir POS SakuPOS](docs/screenshots/02_pos_kasir.png) |

| Offline Preview Bill (58mm/80mm & Export PNG) | CMS - Laporan Keuangan & Riwayat Shift |
| :---: | :---: |
| ![Offline Preview Bill SakuPOS](docs/screenshots/03_bill_preview.png) | ![Laporan Keuangan SakuPOS](docs/screenshots/04_cms_reports.png) |

| CMS - Pengaturan & Custom Branding | CMS - Template Struk & Live Preview Bill |
| :---: | :---: |
| ![Pengaturan SakuPOS](docs/screenshots/05_cms_settings.png) | ![Template Struk SakuPOS](docs/screenshots/06_cms_bill_template.png) |

## Fitur Utama

- **100% Offline-First (SQLite Lokal):** Semua data menu, meja, stok, shift kasir, transaksi, pengeluaran, dan laporan tersimpan aman di perangkat (**Android HP & Tablet**, **Windows Desktop**, & **Web**) tanpa internet maupun biaya langganan.
- **Kasir Lengkap untuk UMKM F&B:** Manajemen Meja (*Dine In*), *Take Away*, *Order Online*, *Open Bill* (simpan & lanjutkan pesanan), catatan per item, dual pricing, bundling, diskon, pembayaran Cash & QRIS, serta *Void Bill*.
- **Shift Kasir & Laporan Keuangan:** Wajib buka shift sebelum transaksi, tutup shift (*blind closing*) dengan **Z-Report** & rekap setoran laci kasir, laporan laba/rugi harian, catatan pengeluaran, dan ekspor CSV.
- **Cetak Struk Thermal ESC/POS (58mm/80mm) & Preview Bill PNG:** Cetak struk & Z-Report langsung secara offline via Bluetooth (Android) atau USB/Bluetooth/LAN (Windows), lengkap dengan kustomisasi template struk & logo toko.
- **Adaptif, Aman & Multi-Brand:** Tampilan adaptif HP Portrait & Tablet Landscape, Wizard Onboarding 30 detik, proteksi PIN 6 digit (Admin & Staff), backup/restore `.sqlite` + pengingat berkala, serta kustomisasi brand sendiri.

> **Riwayat Fitur & Pembaruan Terbaru:** Lihat daftar lengkap perubahan tiap versi di **[CHANGELOG.md](CHANGELOG.md)** atau halaman **[GitHub Releases](https://github.com/harismuda/sakupos/releases)**.

## Akses Awal (Install Baru)

Saat pertama kali dibuka, **Wizard Onboarding 30 Detik** akan memandu Anda mengatur nama usaha, membuat **PIN Admin 6 digit** sendiri, dan memilih data awal (data contoh atau kosong). Untuk database lama tanpa onboarding, kredensial default adalah Role `Admin` dengan PIN `123456`.

## Cara Menghubungkan Printer Thermal (58mm / 80mm)

### Android (HP / Tablet - Bluetooth)
1. Nyalakan printer thermal Bluetooth lalu lakukan **pairing sekali** melalui **Pengaturan Bluetooth Android** (PIN bawaan printer umumnya `0000` atau `1234`).
2. Buka **SakuPOS -> CMS Admin -> Pengaturan -> Printer Thermal (ESC/POS)** -> izinkan akses Bluetooth jika diminta, lalu daftar perangkat yang sudah ter-pair akan muncul otomatis.
3. Ketuk nama printer untuk memilihnya, lalu tekan **Test Print** untuk memastikan hasil cetak rapi.
4. *(Opsional)* Aktifkan **Auto-Print setelah Bayar** agar struk langsung tercetak otomatis setiap transaksi selesai.

### Windows Desktop (Laptop / PC - USB, Bluetooth, atau LAN)
1. Pastikan printer thermal sudah terpasang dan terbaca di **Windows Settings -> Bluetooth & devices -> Printers & scanners**.
2. Buka **SakuPOS -> CMS Admin -> Pengaturan -> Printer Thermal (ESC/POS)** -> daftar printer Windows akan muncul otomatis.
3. Pilih printer thermal Anda -> tekan **Test Print** -> siap digunakan untuk cetak struk langsung.

> **Tips:** Lebar kertas cetak (`58mm` atau `80mm`) otomatis mengikuti pilihan di **Pengaturan -> Template Struk & Preview Bill**. Jika tidak memakai printer thermal (atau di versi Web), gunakan tombol **Preview Bill -> Simpan / Bagikan PNG**.

## Unduh Rilis Siap Pakai

Rilis resmi **Android APK** & **Windows Desktop (.zip)** tersedia di:
👉 https://github.com/harismuda/sakupos/releases/latest

## Menjalankan Secara Lokal

Prasyarat: **Flutter SDK (stable)**.

```bash
# 1. Install dependencies
flutter pub get

# 2. Jalankan di Chrome (Web)
flutter run -d chrome

# 3. Jalankan di Windows Desktop (membutuhkan Visual Studio C++ Desktop workload)
flutter run -d windows

# 4. Jalankan static analysis & seluruh unit/widget test
flutter analyze
flutter test
```

## Tech Stack

- **Framework:** Flutter & Dart
- **Database Lokal:** Drift (`drift` + `drift_flutter`) SQLite
- **State Management:** Riverpod (`flutter_riverpod`)
- **Routing:** GoRouter (`go_router`)
- **UI & Ikon:** Bundled Poppins Fonts + Font Awesome (`font_awesome_flutter`)

## Kontribusi

Kontribusi dari komunitas sangat terbuka! Sebelum melaporkan bug atau mengirim Pull Request, silakan baca [CONTRIBUTING.md](CONTRIBUTING.md) dan [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Dukung Pengembangan SakuPOS

SakuPOS dapat digunakan **100% gratis** untuk operasional UMKM Anda. Jika aplikasi ini bermanfaat untuk usaha Anda, Anda bisa mendukung pengembangannya secara sukarela melalui:

- **SociaBuzz Tribe (QRIS / GoPay / OVO / DANA / ShopeePay / Bank):** https://sociabuzz.com/harismuda/tribe

## License

Proyek ini dirilis dengan lisensi **MIT** - lihat file [LICENSE](LICENSE) untuk detail lengkap.

## Kontributor

Terima kasih kepada seluruh kontributor yang telah membantu mengembangkan SakuPOS:

<a href="https://github.com/harismuda/sakupos/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=harismuda/sakupos" alt="Kontributor SakuPOS" />
</a>
