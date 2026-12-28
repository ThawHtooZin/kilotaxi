import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/models.dart';
import '../design/kilo_ui.dart';
import '../design/language_button.dart';
import '../design/navigation.dart';
import '../meter/meter_controller.dart';
import '../screens/settings_forms.dart';
import '../screens/earnings_screen.dart';
import '../screens/settings_screen.dart' show PrinterScanner;
import '../services/receipt_service.dart';

String _money(num value) => NumberFormat.decimalPattern('en_US').format(value);

class DriverToolsPage extends StatelessWidget {
  final MeterController controller;
  final WidgetBuilder historyBuilder;
  final VoidCallback onSignOut;
  const DriverToolsPage({
    super.key,
    required this.controller,
    required this.historyBuilder,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) => KPage(
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final unread = (controller.driverTools['announcements'] as List? ?? [])
            .where((item) => item['read_at'] == null)
            .length;
        final entries = <(KSymbol, String, WidgetBuilder)>[
          (KSymbol.history, 'Trip history', historyBuilder),
          (
            KSymbol.gauge,
            'Earnings',
            (_) => DriverEarningsPage(controller: controller),
          ),
          for (final name in [
            'Driver profile',
            'Vehicle',
            'Fare settings',
            'Wallet history',
            'Announcements',
            'Receipt and printer',
            'Location settings',
          ])
            (
              KSymbol.gauge,
              name,
              (_) => DriverToolSection(controller: controller, section: name),
            ),
        ];
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    KRoundButton(
                      KSymbol.back,
                      'Back',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    LanguageButton(controller: controller),
                  ],
                ),
                const SizedBox(height: 22),
                const KText('Driver tools', size: 32, weight: FontWeight.w800),
                KText(
                  controller.settings['driver_name'] as String? ?? '',
                  color: KiloColors.muted,
                ),
                const SizedBox(height: 18),
                for (final (icon, label, page) in entries) ...[
                  KTap(
                    onTap: () =>
                        Navigator.of(context).push(kiloRoute(page(context))),
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: KiloColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: KiloColors.line),
                      ),
                      child: Row(
                        children: [
                          KIcon(icon, color: KiloColors.amber),
                          const SizedBox(width: 12),
                          Expanded(
                            child: KText(label, weight: FontWeight.w700),
                          ),
                          if (label == 'Announcements' && unread > 0)
                            KText(
                              '$unread',
                              color: KiloColors.amber,
                              weight: FontWeight.w700,
                            ),
                          const KIcon(
                            KSymbol.arrow,
                            size: 18,
                            color: KiloColors.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
                KButton(
                  'Sign out',
                  icon: KSymbol.logout,
                  color: KiloColors.red,
                  onTap: onSignOut,
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class DriverEarningsPage extends StatelessWidget {
  final MeterController controller;
  const DriverEarningsPage({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => KPage(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              KRoundButton(
                KSymbol.back,
                'Back',
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: KText('Earnings', size: 26, weight: FontWeight.w800),
              ),
              LanguageButton(controller: controller),
            ],
          ),
        ),
        Expanded(child: EarningsScreen(controller: controller)),
      ],
    ),
  );
}

class DriverToolSection extends StatelessWidget {
  final MeterController controller;
  final String section;
  const DriverToolSection({
    super.key,
    required this.controller,
    required this.section,
  });

  Future<void> _printer(BuildContext context) async {
    final service = ReceiptService();
    try {
      await service.permission();
      if (!context.mounted) return;
      final device = await showDialog<DiscoveredDevice>(
        context: context,
        builder: (_) => const PrinterScanner(),
      );
      if (device == null || !context.mounted) return;
      final values =
          await SettingsForm.show(context, 'Printer characteristics', [
            SettingField(
              'printer_service',
              'Service UUID',
              controller.settings['printer_service'] as String? ?? '',
              required: true,
            ),
            SettingField(
              'printer_characteristic',
              'Characteristic UUID',
              controller.settings['printer_characteristic'] as String? ?? '',
              required: true,
            ),
          ]);
      if (values != null) {
        await controller.updateSettings({
          ...values,
          'printer_device': device.id,
          'printer_name': device.name,
        });
      }
    } catch (error) {
      if (context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            content: Text(error.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => KPage(
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;
        final notices = controller.driverTools['announcements'] as List? ?? [];
        final wallet = controller.driverTools['wallet'] as Map? ?? {};
        Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(child: KText(label, color: KiloColors.muted)),
              Flexible(child: KText(value, weight: FontWeight.w700)),
            ],
          ),
        );
        final content = <Widget>[];
        switch (section) {
          case 'Driver profile':
            content.addAll([
              line('Driver', settings['driver_name']?.toString() ?? '—'),
              line('Phone number', settings['phone']?.toString() ?? '—'),
            ]);
          case 'Vehicle':
            content.addAll([
              line(
                'Vehicle model',
                settings['vehicle_model']?.toString() ?? '—',
              ),
              line('Registration', settings['registration']?.toString() ?? '—'),
            ]);
          case 'Fare settings':
            content.addAll([
              for (final fare in controller.fares) ...[
                KText(
                  '${fare.area == 'outside' ? 'Outside city' : 'City'} · ${fare.name}',
                  weight: FontWeight.w700,
                ),
                line('Base fare', '${_money(fare.baseFare)} MMK'),
                line('Distance', '${_money(fare.perKm)} MMK / km'),
                if (fare.usesWaitingMinutes && fare.waitingFreeMinutes != null)
                  line('Free waiting time', '${fare.waitingFreeMinutes} min'),
                line(
                  'Waiting',
                  fare.usesWaitingMinutes
                      ? '${_money(fare.waitingPerMinute!)} MMK / min'
                      : '${_money(fare.waitingBlockAmount ?? 0)} MMK / ${fare.waitingBlockMinutes ?? 0} min',
                ),
                const SizedBox(height: 12),
              ],
            ]);
          case 'Wallet history':
            content.addAll([
              line('Balance', '${_money(wallet['balance'] as num? ?? 0)} MMK'),
              for (final entry in wallet['entries'] as List? ?? [])
                line(
                  '${entry['reason']} · ${_date(entry['created_at'])}',
                  '${_money(entry['amount'] as num)} MMK',
                ),
            ]);
          case 'Announcements':
            content.addAll([
              if (notices.isEmpty)
                const KText('No announcements yet.', color: KiloColors.muted),
              for (final notice in notices) ...[
                KText(
                  notice['title'] as String,
                  size: 19,
                  weight: FontWeight.w700,
                ),
                KText(
                  _date(notice['created_at']),
                  color: KiloColors.muted,
                  size: 12,
                ),
                const SizedBox(height: 6),
                KText(notice['message'] as String),
                if (notice['read_at'] == null) ...[
                  const SizedBox(height: 8),
                  KButton(
                    'Mark as read',
                    onTap: () =>
                        controller.readAnnouncement(intValue(notice['id'])),
                  ),
                ],
                const SizedBox(height: 18),
              ],
            ]);
          case 'Language':
            for (final (code, label) in [('en', 'English'), ('my', 'မြန်မာ')]) {
              content.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: KButton(
                    label,
                    color: settings['language'] == code
                        ? KiloColors.amber
                        : KiloColors.raised,
                    foreground: settings['language'] == code
                        ? KiloColors.ink
                        : KiloColors.text,
                    onTap: () => controller.updateSettings({'language': code}),
                  ),
                ),
              );
            }
          case 'Receipt and printer':
            content.addAll([
              line('Printer', settings['printer_name']?.toString() ?? '—'),
              KButton('Select printer', onTap: () => _printer(context)),
              const SizedBox(height: 10),
              KButton(
                'Receipt settings',
                onTap: () async {
                  final values =
                      await SettingsForm.show(context, 'Receipt settings', [
                        SettingField(
                          'receipt_header',
                          'Receipt header',
                          settings['receipt_header'] as String? ?? '',
                        ),
                        SettingField(
                          'receipt_footer',
                          'Receipt footer',
                          settings['receipt_footer'] as String? ?? '',
                        ),
                      ]);
                  if (values != null) await controller.updateSettings(values);
                },
              ),
            ]);
          case 'Location settings':
            content.add(
              KButton(
                'Open location settings',
                onTap: controller.openMapLocationSettings,
              ),
            );
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    KRoundButton(
                      KSymbol.back,
                      'Back',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    LanguageButton(controller: controller),
                  ],
                ),
                const SizedBox(height: 22),
                KText(section, size: 30, weight: FontWeight.w800),
                const SizedBox(height: 18),
                if (section == 'Wallet history' || section == 'Announcements')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: KButton('Refresh', onTap: controller.refreshTools),
                  ),
                ...content,
              ],
            ),
          ),
        );
      },
    ),
  );

  static String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? '—'
        : DateFormat('dd MMM yyyy').format(date.toLocal());
  }
}

class FarePickerPage extends StatelessWidget {
  final MeterController controller;
  const FarePickerPage({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => KPage(
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  KRoundButton(
                    KSymbol.back,
                    'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  LanguageButton(controller: controller),
                ],
              ),
              const SizedBox(height: 22),
              const KText('Select fare', size: 32, weight: FontWeight.w800),
              const SizedBox(height: 16),
              for (final fare in controller.fares) ...[
                KTap(
                  onTap: () async {
                    await controller.selectFare(fare.id);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: KiloColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: controller.selectedFare.id == fare.id
                            ? KiloColors.amber
                            : KiloColors.line,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        KText(
                          '${fare.area == 'outside' ? 'Outside city' : 'City'} · ${fare.name}',
                          size: 18,
                          weight: FontWeight.w700,
                        ),
                        KText(
                          '${_money(fare.baseFare)} MMK + ${_money(fare.perKm)} MMK / km',
                          color: KiloColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showUpdateNotice(
  BuildContext context,
  MeterController controller,
) async {
  final policy = controller.driverTools['policy'] as Map? ?? {};
  final link =
      policy[Platform.isIOS ? 'ios_store_url' : 'android_store_url'] as String?;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Update required'),
      content: const Text('Update Kilo Taxi before starting a new trip.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        if (link != null)
          TextButton(
            onPressed: () async {
              final uri = Uri.tryParse(link);
              if (uri != null && uri.scheme == 'https') {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            child: const Text('Update app'),
          ),
      ],
    ),
  );
}
