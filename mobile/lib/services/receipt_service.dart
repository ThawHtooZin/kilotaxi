import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import '../data/models.dart';

class ReceiptService {
  final FlutterReactiveBle ble = FlutterReactiveBle();
  final _number = NumberFormat('#,##0');

  String text(TripRecord trip, Json settings) {
    final amounts = trip.breakdown;
    final date = DateFormat('yyyy-MM-dd HH:mm');
    final lines = <String>[
      (settings['receipt_header'] as String? ?? 'Kilo Taxi'),
      if ((settings['group_name'] as String? ?? '').isNotEmpty)
        settings['group_name'] as String,
      if ((settings['registration'] as String? ?? '').isNotEmpty)
        'Vehicle: ${settings['registration']}',
      if ((settings['driver_name'] as String? ?? '').isNotEmpty)
        'Driver: ${settings['driver_name']}',
      'Trip receipt',
      '${date.format(trip.startedAt.toLocal())} - ${date.format((trip.endedAt ?? DateTime.now()).toLocal())}',
      'Distance: ${(trip.distanceMeters / 1000).toStringAsFixed(2)} km',
      'Duration: ${trip.activeMs ~/ 60000} min',
      'Base: ${_number.format(amounts['base_mmk'])} MMK',
      'Distance: ${_number.format(amounts['distance_mmk'])} MMK',
      'Waiting: ${_number.format(amounts['waiting_mmk'])} MMK',
      for (final extra in trip.extras)
        '${extra['label'] as String}: ${_number.format(extra['amount'])} MMK',
      if ((amounts['adjustment_mmk'] as int) > 0)
        'Minimum / rounding: ${_number.format(amounts['adjustment_mmk'])} MMK',
      'Total: ${_number.format(trip.total)} MMK',
      settings['receipt_footer'] as String? ?? 'Thank you',
    ];
    return lines.where((line) => line.isNotEmpty).join('\n');
  }

  Future<void> permission() async {
    if (Platform.isAndroid) {
      final result = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();
      if (result.values.any((status) => !status.isGranted)) {
        throw Exception(
          'Bluetooth permission is required. Enable it in phone settings.',
        );
      }
    } else if (Platform.isIOS) {
      final status = await Permission.bluetooth.request();
      if (status.isDenied ||
          status.isPermanentlyDenied ||
          status.isRestricted) {
        throw Exception(
          'Bluetooth permission is required. Enable it in phone settings.',
        );
      }
    }
  }

  Future<void> printText(String content, Json settings) async {
    await permission();
    final device = settings['printer_device'] as String? ?? '';
    final service = settings['printer_service'] as String? ?? '';
    final characteristic = settings['printer_characteristic'] as String? ?? '';
    if (device.isEmpty || service.isEmpty || characteristic.isEmpty) {
      throw Exception('Configure a BLE printer in settings first.');
    }
    final target = QualifiedCharacteristic(
      deviceId: device,
      serviceId: Uuid.parse(service),
      characteristicId: Uuid.parse(characteristic),
    );
    final connected = Completer<void>();
    final subscription = ble
        .connectToDevice(
          id: device,
          connectionTimeout: const Duration(seconds: 15),
          servicesWithCharacteristicsToDiscover: {
            target.serviceId: [target.characteristicId],
          },
        )
        .listen(
          (update) {
            if (update.connectionState == DeviceConnectionState.connected &&
                !connected.isCompleted) {
              connected.complete();
            }
            if (update.connectionState == DeviceConnectionState.disconnected &&
                !connected.isCompleted) {
              connected.completeError(Exception('Printer disconnected.'));
            }
          },
          onError: (Object error) {
            if (!connected.isCompleted) connected.completeError(error);
          },
        );
    try {
      await connected.future.timeout(const Duration(seconds: 18));
      final bytes = [0x1b, 0x40, ...utf8.encode(content), 0x0a, 0x0a, 0x0a];
      for (var index = 0; index < bytes.length; index += 20) {
        final end = (index + 20 < bytes.length) ? index + 20 : bytes.length;
        await ble.writeCharacteristicWithResponse(
          target,
          value: bytes.sublist(index, end),
        );
      }
    } finally {
      await subscription.cancel();
    }
  }
}
