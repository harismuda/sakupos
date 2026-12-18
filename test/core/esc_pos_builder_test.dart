import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/utils/esc_pos_builder.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/backup_repository.dart';

void main() {
  test('EscPosBuilder encodes 58mm and 80mm transaction receipts with ESC/POS commands', () {
    final tx = Transaction(
      id: 1,
      invoiceNo: 'INV-20261210-001',
      orderType: 'dine_in',
      paymentMethod: 'cash',
      subtotal: 45000,
      discountType: 'percent',
      discountValue: 10,
      discountAmount: 5000,
      totalAmount: 40000,
      cashReceived: 50000,
      changeAmount: 10000,
      userId: 1,
      cashierName: 'Admin',
      status: 'completed',
      voidReason: '',
      voidedByName: null,
      voidedAt: null,
      createdAt: DateTime(2026, 12, 10, 10, 30),
    );
    final items = [
      const TransactionItem(
        id: 1,
        transactionId: 1,
        itemType: 'product',
        refId: 10,
        itemName: 'Kopi Susu Gula Aren',
        unitPrice: 20000,
        qty: 2,
        lineTotal: 40000,
        note: '',
      ),
      const TransactionItem(
        id: 2,
        transactionId: 1,
        itemType: 'bundle',
        refId: 2,
        itemName: 'Paket Hemat Pagi',
        unitPrice: 5000,
        qty: 1,
        lineTotal: 5000,
        note: '',
      ),
    ];

    final bytes58 = buildTransactionReceiptBytes(
      brand: const BrandSettings(
        storeName: 'Kedai Saku',
        storeTagline: 'Kopi & Roti',
        storeAddress: 'Jl. Merdeka No. 10',
        storePhone: '08123456789',
        billPaperWidth: '58mm',
        receiptFooter: 'Terima kasih sudah mampir!',
      ),
      transaction: tx,
      items: items,
    );

    // Starts with ESC @ (init) and ends with GS V B 0 (partial cut)
    expect(bytes58.sublist(0, 2), [0x1B, 0x40]);
    expect(bytes58.sublist(bytes58.length - 4), [0x1D, 0x56, 0x42, 0x00]);

    final text58 = ascii.decode(bytes58, allowInvalid: true);
    expect(text58, contains('KEDAI SAKU'));
    expect(text58, contains('INV-20261210-001'));
    expect(text58, contains('Kopi Susu Gula Aren'));
    expect(text58, contains('Paket Hemat Pagi [Paket]'));
    expect(text58, contains('Diskon (10%)'));
    expect(text58, contains('TOTAL'));
    expect(text58, contains('Kembalian'));
    expect(text58, contains('Terima kasih sudah mampir!'));
    expect(text58, contains('Powered by SakuPOS'));
    // 58mm divider is 32 chars wide
    expect(text58, contains('=' * 32));

    final bytes80 = buildTransactionReceiptBytes(
      brand: const BrandSettings(
        storeName: 'Kedai Saku',
        billPaperWidth: '80mm',
      ),
      transaction: tx,
      items: items,
    );
    final text80 = ascii.decode(bytes80, allowInvalid: true);
    // 80mm divider is 48 chars wide
    expect(text80, contains('=' * 48));
  });

  test('buildTestPrintBytes includes printer name and paper width', () {
    final bytes = buildTestPrintBytes(
      brand: const BrandSettings(storeName: 'SakuPOS', billPaperWidth: '58mm'),
      printerName: 'RPP02N',
    );
    final text = ascii.decode(bytes, allowInvalid: true);
    expect(text, contains('TEST PRINT BERHASIL'));
    expect(text, contains('RPP02N'));
    expect(text, contains('58mm (32 kolom)'));
  });

  test('encodeRgbaToRaster emits valid GS v 0 header and monochrome bits', () {
    // 8x1 row: 4 black opaque pixels, 2 white opaque pixels, 2 transparent pixels
    final rgba = Uint8List.fromList([
      0, 0, 0, 255,
      0, 0, 0, 255,
      0, 0, 0, 255,
      0, 0, 0, 255,
      255, 255, 255, 255,
      255, 255, 255, 255,
      0, 0, 0, 0,
      0, 0, 0, 0,
    ]);
    final raster = EscPosBuilder.encodeRgbaToRaster(
      rgba: rgba,
      width: 8,
      height: 1,
    );
    // GS v 0 m=0 xL=1 xH=0 yL=1 yH=0 + 1 data byte (0b11110000 = 0xF0)
    expect(raster, [0x1D, 0x76, 0x30, 0x00, 1, 0, 1, 0, 0xF0]);
  });

  test('buildShiftZReportBytes includes expected cash, actual cash, and cash difference', () {
    final shift = CashierShift(
      id: 7,
      openedByUserId: 1,
      openedByName: 'Ana',
      openedAt: DateTime(2026, 12, 13, 8, 0),
      openingCash: 100000,
      openingNote: '',
      status: 'closed',
      closedByUserId: 1,
      closedByName: 'Ana',
      closedAt: DateTime(2026, 12, 13, 17, 0),
      cashSales: 250000,
      qrisSales: 150000,
      voidCount: 0,
      voidAmount: 0,
      transactionCount: 15,
      expectedCash: 350000,
      actualCash: 345000,
      cashDifference: -5000,
      closingNote: 'Kurang receh 5rb',
    );
    final bytes = buildShiftZReportBytes(
      brand: const BrandSettings(storeName: 'Kedai Ana', billPaperWidth: '58mm'),
      shift: shift,
    );
    final text = ascii.decode(bytes, allowInvalid: true);
    expect(text, contains('Z-REPORT & SETORAN KASIR'));
    expect(text, contains('Uang Seharusnya'));
    expect(text, contains('Uang di Laci'));
    expect(text, contains('KURANG'));
    expect(text, contains('Kurang receh 5rb'));
  });
}
