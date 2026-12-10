import 'dart:typed_data';

bool get supportsBluetoothThermalPrinter => false;

class BluetoothPrinterDevice {
  const BluetoothPrinterDevice({
    required this.name,
    required this.address,
  });

  final String name;
  final String address;
}

class ThermalPrinterException implements Exception {
  const ThermalPrinterException(this.message);
  final String message;

  @override
  String toString() => message;
}

Future<List<BluetoothPrinterDevice>> getPairedBluetoothPrinters() async {
  throw const ThermalPrinterException(
    'Cetak printer thermal Bluetooth hanya tersedia di perangkat Android.',
  );
}

Future<void> printEscPosBytes({
  required String address,
  required Uint8List bytes,
}) async {
  throw const ThermalPrinterException(
    'Cetak printer thermal Bluetooth hanya tersedia di perangkat Android.',
  );
}
