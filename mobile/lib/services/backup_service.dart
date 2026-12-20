import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../meter/meter_controller.dart';

class BackupService {
  Future<String?> pick() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    final bytes = result?.files.single.bytes;
    return bytes == null ? null : utf8.decode(bytes);
  }

  Future<void> export(MeterController controller) async {
    final settings = Map<String, dynamic>.from(controller.settings)
      ..remove('paired_driver_id');
    final backup = await controller.store.exportBackup(settings);
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(backup)));
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/json')],
        fileNameOverrides: ['kilo-taxi-backup.json'],
      ),
    );
  }

  Future<void> copy(MeterController controller) async {
    final settings = Map<String, dynamic>.from(controller.settings)
      ..remove('paired_driver_id');
    final backup = await controller.store.exportBackup(settings);
    await Clipboard.setData(ClipboardData(text: jsonEncode(backup)));
  }

  Future<void> restore(MeterController controller, String text) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map) throw const FormatException('Invalid backup format.');
    await controller.restore(Map<String, dynamic>.from(decoded));
  }
}
