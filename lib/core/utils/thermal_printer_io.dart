import 'dart:io';

import 'package:flutter/services.dart';

const MethodChannel _printerChannel =
    MethodChannel('com.seporsi.seporsi_mini_pos/printer');

/// True on Android devices where Bluetooth Classic SPP printing is available.
bool get supportsBluetoothThermalPrinter => Platform.isAndroid;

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

/// Lists paired (bonded) Bluetooth devices from Android Bluetooth settings.
Future<List<BluetoothPrinterDevice>> getPairedBluetoothPrinters() async {
  if (!Platform.isAndroid) {
    throw const ThermalPrinterException(
      'Cetak printer thermal Bluetooth hanya tersedia di perangkat Android.',
    );
  }
  try {
    final raw = await _printerChannel.invokeMethod<List<dynamic>>(
      'getBondedDevices',
    );
    if (raw == null) return const [];
    return raw.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      return BluetoothPrinterDevice(
        name: (map['name'] ?? 'Printer Bluetooth').toString(),
        address: (map['address'] ?? '').toString(),
      );
    }).where((d) => d.address.isNotEmpty).toList();
  } on PlatformException catch (e) {
    throw ThermalPrinterException(
      e.message ?? 'Gagal membaca daftar printer Bluetooth.',
    );
  }
}

/// Sends raw ESC/POS [bytes] to the paired Bluetooth printer at [address].
Future<void> printEscPosBytes({
  required String address,
  required Uint8List bytes,
}) async {
  if (!Platform.isAndroid) {
    throw const ThermalPrinterException(
      'Cetak printer thermal Bluetooth hanya tersedia di perangkat Android.',
    );
  }
  if (address.trim().isEmpty) {
    throw const ThermalPrinterException(
      'Printer belum dipilih. Atur printer di CMS -> Pengaturan -> Printer Thermal.',
    );
  }
  try {
    await _printerChannel.invokeMethod<String>(
      'printBytes',
      {
        'address': address.trim(),
        'bytes': bytes,
      },
    );
  } on PlatformException catch (e) {
    throw ThermalPrinterException(
      e.message ?? 'Gagal mencetak ke printer Bluetooth.',
    );
  }
}
