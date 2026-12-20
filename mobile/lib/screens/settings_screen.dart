import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../data/models.dart';
import '../meter/meter_controller.dart';
import '../services/backup_service.dart';
import 'settings_forms.dart';
import 'help_screen.dart';
import 'trip_screen.dart';
import 'ui.dart';

class SettingsScreen extends StatelessWidget {
  final MeterController controller;
  const SettingsScreen({super.key, required this.controller});

  String t(String s) => tr(controller, s);

  Future<void> _profile(BuildContext context, bool vehicle) async {
    final keys = vehicle
        ? {
            'vehicle_model': 'Vehicle model',
            'registration': 'Registration',
            'group_name': 'Taxi group',
          }
        : {'driver_name': 'Name', 'phone': 'Phone'};
    final values = await SettingsForm.show(
      context,
      t(vehicle ? 'Vehicle information' : 'Driver profile'),
      [
        for (final entry in keys.entries)
          SettingField(
            entry.key,
            t(entry.value),
            controller.settings[entry.key]?.toString() ?? '',
          ),
      ],
    );
    if (values != null) await controller.updateSettings(values);
  }

  Future<void> _receipt(BuildContext context) async {
    final values = await SettingsForm.show(context, t('Receipt & printer'), [
      SettingField(
        'receipt_header',
        t('Receipt header'),
        controller.settings['receipt_header'] as String? ?? '',
      ),
      SettingField(
        'receipt_footer',
        t('Receipt footer'),
        controller.settings['receipt_footer'] as String? ?? '',
      ),
      SettingField(
        'printer_service',
        'BLE service UUID',
        controller.settings['printer_service'] as String? ?? '',
      ),
      SettingField(
        'printer_characteristic',
        'BLE write characteristic UUID',
        controller.settings['printer_characteristic'] as String? ?? '',
      ),
    ]);
    if (values != null) await controller.updateSettings(values);
  }

  Future<void> _logo() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 75,
    );
    if (image != null) {
      await controller.updateSettings({
        'group_logo': base64Encode(await image.readAsBytes()),
      });
    }
  }

  Future<void> _scan(BuildContext context) async {
    await receiptService.permission();
    if (!context.mounted) return;
    final device = await showDialog<DiscoveredDevice>(
      context: context,
      builder: (_) => const PrinterScanner(),
    );
    if (device != null) {
      await controller.updateSettings({
        'printer_device': device.id,
        'printer_name': device.name,
      });
    }
  }

  Future<void> _pair(BuildContext context) async {
    final values = await SettingsForm.show(context, t('Pair device'), [
      SettingField(
        'api_url',
        t('API address'),
        controller.settings['api_url'] as String? ?? '',
        required: true,
      ),
      SettingField(
        'credential',
        t('Device credential'),
        '',
        required: true,
        secret: true,
      ),
    ]);
    if (values != null) {
      await controller.pair(values['api_url']!, values['credential']!);
    }
  }

  Future<void> _address(BuildContext context) async {
    final values = await SettingsForm.show(context, t('API address'), [
      SettingField(
        'api_url',
        t('API address'),
        controller.settings['api_url'] as String? ?? '',
        required: true,
      ),
    ]);
    if (values == null) return;
    final address = controller.fleet.normalizeBase(values['api_url']!);
    if (controller.settings['paired_driver_id'] != null &&
        address != controller.settings['api_url']) {
      if (!context.mounted) return;
      if (!await confirmAction(
        context,
        'Change API address?',
        'The current device will be unpaired.',
        t('Confirm'),
      )) {
        return;
      }
      await controller.unpair();
    }
    await controller.updateSettings({'api_url': address});
    await controller.refreshFleet();
  }

  Future<void> _restore(BuildContext context, {bool file = false}) async {
    final String? text;
    if (file) {
      text = await BackupService().pick();
    } else {
      text = await showDialog<String>(
        context: context,
        builder: (_) => const RestoreDialog(),
      );
    }
    if (text == null || !context.mounted) return;
    if (await confirmAction(
      context,
      'Restore backup?',
      'Matching trip records and settings will be updated. A copy of the current data is kept locally.',
      t('Confirm'),
    )) {
      await BackupService().restore(controller, text);
    }
  }

  void _openMenu(
    BuildContext context,
    String title,
    List<(String, IconData, Future<void> Function())> actions,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(t(title)),
        children: [
          for (final action in actions)
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(dialog);
                runAction(context, action.$3);
              },
              child: Row(
                children: [
                  Icon(action.$2),
                  const SizedBox(width: 12),
                  Expanded(child: Text(t(action.$1))),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = controller.settings;
    Widget tile(
      String title,
      IconData icon,
      VoidCallback action, {
      String? subtitle,
    }) => ListTile(
      leading: Icon(icon),
      title: Text(t(title)),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: action,
    );
    Widget heading(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(
        t(title),
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
    return ListView(
      children: [
        heading('Driver profile'),
        tile(
          'Driver profile',
          Icons.person_outline,
          () => runAction(context, () => _profile(context, false)),
        ),
        tile(
          'Vehicle information',
          Icons.directions_car_outlined,
          () => runAction(context, () => _profile(context, true)),
        ),
        tile(
          'Taxi group logo',
          Icons.image_outlined,
          () => _openMenu(context, 'Taxi group logo', [
            ('Choose image', Icons.photo_library_outlined, _logo),
            (
              'Remove logo',
              Icons.delete_outline,
              () => controller.updateSettings({'group_logo': ''}),
            ),
          ]),
          subtitle: (settings['group_logo'] as String? ?? '').isEmpty
              ? 'No logo selected'
              : 'Logo saved',
        ),
        tile(
          'Fare configuration',
          Icons.tune,
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => FareSettingsScreen(controller: controller),
            ),
          ),
        ),
        heading('Receipt & printer'),
        tile(
          'Receipt & printer',
          Icons.receipt_long_outlined,
          () => _openMenu(context, 'Receipt & printer', [
            (
              'Edit receipt & printer',
              Icons.edit_outlined,
              () => _receipt(context),
            ),
            ('Scan printers', Icons.bluetooth_searching, () => _scan(context)),
            (
              'Test print',
              Icons.print_outlined,
              () async {
                await receiptService.printText(
                  'Kilo Taxi\nPrinter connection successful.\n',
                  settings,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Test sent to printer.')),
                  );
                }
              },
            ),
          ]),
          subtitle: settings['printer_name'] as String? ?? '',
        ),
        heading('Preferences'),
        SwitchListTile(
          title: Text(t('Dark mode')),
          secondary: const Icon(Icons.dark_mode_outlined),
          value: settings['dark'] == true,
          onChanged: (v) =>
              runAction(context, () => controller.updateSettings({'dark': v})),
        ),
        SwitchListTile(
          title: Text(t('Screen wake lock')),
          secondary: const Icon(Icons.screen_lock_portrait),
          value: settings['wake_lock'] == true,
          onChanged: (v) => runAction(
            context,
            () => controller.updateSettings({'wake_lock': v}),
          ),
        ),
        SwitchListTile(
          title: Text(t('Sound')),
          secondary: const Icon(Icons.volume_up_outlined),
          value: settings['sound'] == true,
          onChanged: (v) =>
              runAction(context, () => controller.updateSettings({'sound': v})),
        ),
        tile(
          'Language',
          Icons.language,
          () => _openMenu(context, 'Language', [
            (
              'English',
              Icons.language,
              () => controller.updateSettings({'language': 'en'}),
            ),
            (
              'မြန်မာ',
              Icons.language,
              () => controller.updateSettings({'language': 'my'}),
            ),
          ]),
          subtitle: settings['language'] == 'my' ? 'မြန်မာ' : 'English',
        ),
        heading('Fleet connection'),
        tile(
          'Fleet connection',
          Icons.cloud_outlined,
          () => _openMenu(context, 'Fleet connection', [
            ('API address', Icons.link, () => _address(context)),
            ('Pair device', Icons.link, () => _pair(context)),
            ('Unpair device', Icons.link_off, controller.unpair),
            (
              'Refresh fleet settings',
              Icons.refresh,
              () => controller.refreshFleet(),
            ),
            (
              'Sync trips',
              Icons.cloud_upload_outlined,
              () => controller.syncPending(),
            ),
          ]),
          subtitle:
              (settings['paired_driver_id'] == null ? 'Not paired' : 'Paired') +
              (controller.syncStatus.isEmpty
                  ? ''
                  : ' · ${controller.syncStatus}'),
        ),
        heading('Backup'),
        tile(
          'Backup',
          Icons.backup_outlined,
          () => _openMenu(context, 'Backup', [
            (
              'Share backup file',
              Icons.share_outlined,
              () => BackupService().export(controller),
            ),
            ('Copy backup', Icons.copy, () => BackupService().copy(controller)),
          ]),
        ),
        tile(
          'Restore backup',
          Icons.restore,
          () => _openMenu(context, 'Restore backup', [
            (
              'Choose backup file',
              Icons.folder_open,
              () => _restore(context, file: true),
            ),
            ('Paste backup', Icons.paste, () => _restore(context)),
          ]),
        ),
        tile(
          'Help & about',
          Icons.help_outline,
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => HelpScreen(controller: controller),
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.settings_applications_outlined),
          title: const Text('Phone app permissions'),
          onTap: () => openAppSettings(),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class FareSettingsScreen extends StatelessWidget {
  final MeterController controller;
  const FareSettingsScreen({super.key, required this.controller});

  Future<void> _edit(BuildContext context, [FareConfig? fare]) async {
    String t(String s) => tr(controller, s);
    final f = fare ?? controller.selectedFare;
    final values = await SettingsForm.show(
      context,
      t(fare == null ? 'New preset' : 'Edit preset'),
      [
        SettingField(
          'name',
          t('Preset name'),
          fare?.name ?? '',
          required: true,
        ),
        SettingField(
          'base_fare',
          t('Base fare'),
          f.baseFare.toString(),
          number: true,
          min: 0,
          max: 10000000,
        ),
        SettingField(
          'included_meters',
          t('Included distance (m)'),
          f.includedMeters.toString(),
          number: true,
          min: 0,
          max: 1000000,
        ),
        SettingField(
          'per_km',
          t('Rate per km'),
          f.perKm.toString(),
          number: true,
          min: 0,
          max: 1000000,
        ),
        SettingField(
          'per_wait_minute',
          t('Rate per minute'),
          f.perWaitMinute.toString(),
          number: true,
          min: 0,
          max: 1000000,
        ),
        SettingField(
          'minimum_fare',
          t('Minimum fare'),
          f.minimumFare.toString(),
          number: true,
          min: 0,
          max: 10000000,
        ),
        SettingField(
          'waiting_kph',
          t('Waiting threshold (km/h)'),
          f.waitingKph.toString(),
          number: true,
          min: 0,
          max: 100,
        ),
        SettingField(
          'rounding',
          t('Rounding (MMK)'),
          f.rounding.toString(),
          number: true,
          min: 1,
          max: 100000,
        ),
      ],
    );
    if (values == null) return;
    final id = fare != null && fare.id < 0
        ? fare.id
        : -DateTime.now().microsecondsSinceEpoch;
    final updated = FareConfig.fromJson({'id': id, ...values});
    final fares =
        controller.fares
            .where((item) => item.id != id)
            .map((item) => item.toJson())
            .toList()
          ..add(updated.toJson());
    await controller.updateSettings({'fares': fares, 'selected_fare_id': id});
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text(tr(controller, 'Fare configuration'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => runAction(context, () => _edit(context)),
        icon: const Icon(Icons.add),
        label: Text(tr(controller, 'New preset')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final fare in controller.fares)
            Card(
              child: ListTile(
                leading: Icon(
                  controller.selectedFare.id == fare.id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                title: Text(fare.name),
                subtitle: Text(
                  '${mmk(fare.baseFare)} MMK · ${mmk(fare.perKm)} / km',
                ),
                onTap: () => runAction(
                  context,
                  () =>
                      controller.updateSettings({'selected_fare_id': fare.id}),
                ),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: tr(controller, 'Edit preset'),
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () =>
                          runAction(context, () => _edit(context, fare)),
                    ),
                    if (fare.id < 0)
                      IconButton(
                        tooltip: tr(controller, 'Delete'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => runAction(context, () async {
                          if (!await confirmAction(
                            context,
                            'Delete preset?',
                            fare.name,
                            tr(controller, 'Delete'),
                          )) {
                            return;
                          }
                          final remaining = controller.fares
                              .where((item) => item.id != fare.id)
                              .toList();
                          if (remaining.isEmpty) {
                            throw Exception('Keep at least one fare preset.');
                          }
                          await controller.updateSettings({
                            'fares': remaining
                                .map((item) => item.toJson())
                                .toList(),
                            if (controller.selectedFare.id == fare.id)
                              'selected_fare_id': remaining.first.id,
                          });
                        }),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 72),
        ],
      ),
    ),
  );
}

class PrinterScanner extends StatefulWidget {
  const PrinterScanner({super.key});
  @override
  State<PrinterScanner> createState() => _PrinterScannerState();
}

class _PrinterScannerState extends State<PrinterScanner> {
  StreamSubscription<DiscoveredDevice>? subscription;
  final devices = <String, DiscoveredDevice>{};
  String? error;
  @override
  void initState() {
    super.initState();
    subscription = receiptService.ble
        .scanForDevices(withServices: [])
        .listen(
          (device) {
            if (mounted) setState(() => devices[device.id] = device);
          },
          onError: (Object e) {
            if (mounted) setState(() => error = e.toString());
          },
        );
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Scan printers'),
    content: SizedBox(
      width: 360,
      child: devices.isEmpty
          ? Text(error ?? 'Scanning for nearby BLE devices…')
          : ListView(
              shrinkWrap: true,
              children: [
                for (final device in devices.values)
                  ListTile(
                    title: Text(
                      device.name.isEmpty ? 'BLE device' : device.name,
                    ),
                    subtitle: Text(device.id),
                    onTap: () => Navigator.pop(context, device),
                  ),
              ],
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  );
}

class RestoreDialog extends StatefulWidget {
  const RestoreDialog({super.key});
  @override
  State<RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<RestoreDialog> {
  final text = TextEditingController();
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Restore backup'),
    content: TextField(
      controller: text,
      maxLines: 6,
      decoration: const InputDecoration(
        hintText: 'Paste the backup JSON',
        border: OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () async {
          final data = await Clipboard.getData(Clipboard.kTextPlain);
          if (mounted) text.text = data?.text ?? '';
        },
        child: const Text('Paste'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (text.text.trim().isNotEmpty) {
            Navigator.pop(context, text.text.trim());
          }
        },
        child: const Text('Continue'),
      ),
    ],
  );
}
