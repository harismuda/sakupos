import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/l10n/app_strings.dart';

void main() {
  test('AppLocale.parse handles id, en, and fallback cleanly', () {
    expect(AppLocale.parse(null), AppLocale.id);
    expect(AppLocale.parse(''), AppLocale.id);
    expect(AppLocale.parse('id'), AppLocale.id);
    expect(AppLocale.parse('en'), AppLocale.en);
    expect(AppLocale.parse('en_US'), AppLocale.en);
    expect(AppLocale.parse('English'), AppLocale.en);
  });

  test('AppStrings returns Indonesian and English labels accurately', () {
    final id = AppStrings.fromLocale(AppLocale.id);
    final en = AppStrings.fromLocale(AppLocale.en);

    expect(id.tableList, 'Daftar Meja');
    expect(en.tableList, 'Tables');

    expect(id.orderTitle, 'Pesanan');
    expect(en.orderTitle, 'Order');

    expect(id.totalDue, 'Total Bayar');
    expect(en.totalDue, 'Total Due');

    expect(id.saveOrder, 'Simpan Pesanan');
    expect(en.saveOrder, 'Save Order');

    expect(id.openShift, 'Buka Shift');
    expect(en.openShift, 'Open Shift');

    expect(id.cmsSettings, 'Pengaturan');
    expect(en.cmsSettings, 'Settings');
  });
}
