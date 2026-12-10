import 'dart:io';

import 'package:flutter/services.dart';

const MethodChannel _printerChannel =
    MethodChannel('com.seporsi.seporsi_mini_pos/printer');

/// True on Android (Bluetooth Classic SPP) and Windows Desktop (Win32 RAW
/// Spooler for USB, Bluetooth, or LAN thermal printers).
bool get supportsBluetoothThermalPrinter =>
    Platform.isAndroid || Platform.isWindows;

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

/// Lists paired Bluetooth printers (Android) or installed Windows printers.
Future<List<BluetoothPrinterDevice>> getPairedBluetoothPrinters() async {
  if (!supportsBluetoothThermalPrinter) {
    throw const ThermalPrinterException(
      'Cetak printer thermal langsung hanya tersedia di Android & Windows.',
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

/// Sends raw ESC/POS [bytes] to the selected printer at [address].
Future<void> printEscPosBytes({
  required String address,
  required Uint8List bytes,
}) async {
  if (!supportsBluetoothThermalPrinter) {
    throw const ThermalPrinterException(
      'Cetak printer thermal langsung hanya tersedia di Android & Windows.',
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
