import 'dart:convert';
import 'dart:typed_data';

import '../../data/db/app_database.dart';
import '../../data/repositories/backup_repository.dart';
import 'currency_formatter.dart';

String _formatReceiptDateTime(DateTime dt) {
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final y = dt.year.toString().padLeft(4, '0');
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$d/$m/$y $hh:$mm';
}

/// Pure-Dart ESC/POS thermal receipt byte encoder supporting 58mm (32 cols)
/// and 80mm (48 cols) Bluetooth thermal printers with zero native dependencies.
class EscPosBuilder {
  EscPosBuilder({required this.paperWidth})
      : maxCols = paperWidth == '80mm' ? 48 : 32;

  final String paperWidth;
  final int maxCols;
  final BytesBuilder _buffer = BytesBuilder(copy: false);

  static const int _esc = 0x1B;
  static const int _gs = 0x1D;

  /// Reset printer (`ESC @`).
  void init() {
    _buffer.add(const [_esc, 0x40]);
  }

  /// Alignment: 0 = left, 1 = center, 2 = right (`ESC a n`).
  void align(int mode) {
    _buffer.add([_esc, 0x61, mode.clamp(0, 2)]);
  }

  /// Bold on/off (`ESC E n`).
  void bold(bool on) {
    _buffer.add([_esc, 0x45, on ? 1 : 0]);
  }

  /// Double-height/width for store title (`GS ! n`).
  void doubleSize(bool on) {
    _buffer.add([_gs, 0x21, on ? 0x11 : 0x00]);
  }

  /// Sanitizes non-ASCII characters (e.g. bullets/dashes) so cheap 58mm/80mm
  /// printers without UTF-8 codepage never print garbled symbols.
  static String sanitizeAscii(String input) {
    final replaced = input
        .replaceAll('\u2022', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"');
    final buf = StringBuffer();
    for (final code in replaced.runes) {
      if (code >= 0x20 && code <= 0x7E) {
        buf.writeCharCode(code);
      } else if (code == 0x0A) {
        buf.write('\n');
      }
    }
    return buf.toString();
  }

  /// Writes a single line (wrapped to [maxCols] if longer).
  void line(String text, {int? wrapWidth}) {
    final clean = sanitizeAscii(text);
    final limit = wrapWidth ?? maxCols;
    for (final paragraph in clean.split('\n')) {
      final trimmed = paragraph.trimRight();
      if (trimmed.isEmpty) {
        _buffer.addByte(0x0A);
        continue;
      }
      var remaining = trimmed;
      while (remaining.length > limit) {
        var splitAt = remaining.lastIndexOf(' ', limit);
        if (splitAt <= 0) splitAt = limit;
        _buffer.add(ascii.encode(remaining.substring(0, splitAt).trimRight()));
        _buffer.addByte(0x0A);
        remaining = remaining.substring(splitAt).trimLeft();
      }
      if (remaining.isNotEmpty) {
        _buffer.add(ascii.encode(remaining));
        _buffer.addByte(0x0A);
      }
    }
  }

  /// Writes a left-and-right aligned row padded with spaces to [maxCols].
  void row(String left, String right) {
    final l = sanitizeAscii(left);
    final r = sanitizeAscii(right);
    final minGap = 1;
    final maxLeft = maxCols - r.length - minGap;
    if (maxLeft <= 0) {
      line('$l $r');
      return;
    }
    final clippedLeft = l.length > maxLeft ? l.substring(0, maxLeft) : l;
    final spaces = maxCols - clippedLeft.length - r.length;
    final text = '$clippedLeft${' ' * spaces}$r';
    _buffer.add(ascii.encode(text));
    _buffer.addByte(0x0A);
  }

  void divider([String char = '-']) {
    _buffer.add(ascii.encode(char * maxCols));
    _buffer.addByte(0x0A);
  }

  void feed([int lines = 3]) {
    for (var i = 0; i < lines; i++) {
      _buffer.addByte(0x0A);
    }
  }

  /// Partial cut (`GS V 66 0`). Printers without an auto-cutter safely ignore it.
  void cut() {
    _buffer.add(const [_gs, 0x56, 0x42, 0x00]);
  }

  Uint8List build() => _buffer.toBytes();
}

/// Builds ESC/POS bytes for a full customer receipt using [brand] settings.
Uint8List buildTransactionReceiptBytes({
  required BrandSettings brand,
  required Transaction transaction,
  required List<TransactionItem> items,
}) {
  final b = EscPosBuilder(paperWidth: brand.billPaperWidth);
  b.init();

  // Header
  b.align(1);
  b.bold(true);
  b.doubleSize(true);
  b.line(brand.storeName.toUpperCase(), wrapWidth: b.maxCols ~/ 2);
  b.doubleSize(false);
  b.bold(false);

  if (brand.storeTagline.trim().isNotEmpty) {
    b.line(brand.storeTagline.trim());
  }
  if (brand.storeAddress.trim().isNotEmpty) {
    b.line(brand.storeAddress.trim());
  }
  if (brand.storePhone.trim().isNotEmpty) {
    b.line('Telp: ${brand.storePhone.trim()}');
  }

  if (transaction.status == 'voided') {
    b.divider('=');
    b.bold(true);
    b.line('*** TRANSAKSI VOID ***');
    b.bold(false);
  }

  b.align(0);
  b.divider('=');
  b.row('No Nota', transaction.invoiceNo);
  b.row('Tanggal', _formatReceiptDateTime(transaction.createdAt));
  b.row('Kasir', transaction.cashierName);
  b.row('Tipe', transaction.orderType == 'online' ? 'Online' : 'Dine In');
  b.divider('-');

  // Items
  for (final item in items) {
    final title = item.itemType == 'bundle'
        ? '${item.itemName} [Paket]'
        : item.itemName;
    b.line(title);
    b.row(
      '  ${item.qty} x ${formatRupiah(item.unitPrice)}',
      formatRupiah(item.lineTotal),
    );
  }

  b.divider('-');
  b.row('Subtotal', formatRupiah(transaction.subtotal));
  if (transaction.discountAmount > 0) {
    final discLabel = transaction.discountType == 'percent' &&
            transaction.discountValue > 0
        ? 'Diskon (${transaction.discountValue}%)'
        : 'Diskon';
    b.row(discLabel, '-${formatRupiah(transaction.discountAmount)}');
  }

  b.bold(true);
  b.row('TOTAL', formatRupiah(transaction.totalAmount));
  b.bold(false);

  b.divider('-');
  final isCash = transaction.paymentMethod == 'cash';
  b.row('Bayar (${isCash ? 'CASH' : 'QRIS'})', formatRupiah(transaction.cashReceived));
  if (isCash) {
    b.row('Kembalian', formatRupiah(transaction.changeAmount));
  }

  if (transaction.status == 'voided' && transaction.voidReason.trim().isNotEmpty) {
    b.divider('-');
    b.line('Alasan Void: ${transaction.voidReason.trim()}');
  }

  b.divider('=');
  b.align(1);
  if (brand.receiptFooter.trim().isNotEmpty) {
    b.line(brand.receiptFooter.trim());
  } else {
    b.line('Terima kasih!');
  }
  b.feed(1);
  b.line('Powered by SakuPOS');
  b.feed(2);
  b.cut();
  return b.build();
}

/// Builds a short ESC/POS test print ticket to verify pairing & paper width.
Uint8List buildTestPrintBytes({
  required BrandSettings brand,
  required String printerName,
}) {
  final b = EscPosBuilder(paperWidth: brand.billPaperWidth);
  b.init();
  b.align(1);
  b.bold(true);
  b.doubleSize(true);
  b.line(brand.storeName.toUpperCase(), wrapWidth: b.maxCols ~/ 2);
  b.doubleSize(false);
  b.line('TEST PRINT BERHASIL');
  b.bold(false);
  b.align(0);
  b.divider('=');
  b.row('Printer', printerName);
  b.row('Kertas', '${brand.billPaperWidth} (${b.maxCols} kolom)');
  b.row('Waktu', _formatReceiptDateTime(DateTime.now()));
  b.divider('=');
  b.align(1);
  b.line('SakuPOS siap mencetak struk.');
  b.feed(2);
  b.cut();
  return b.build();
}
