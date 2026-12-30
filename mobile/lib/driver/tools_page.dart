import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/models.dart';
import '../design/kilo_ui.dart';
import '../design/language_button.dart';
import '../design/navigation.dart';
import '../meter/meter_controller.dart';
import '../screens/earnings_screen.dart';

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
          (
            KSymbol.driver,
            'Profile',
            (_) =>
                DriverToolSection(controller: controller, section: 'Profile'),
          ),
          (
            KSymbol.menu,
            'Announcements',
            (_) => DriverToolSection(
              controller: controller,
              section: 'Announcements',
            ),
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

  @override
  Widget build(BuildContext context) => KPage(
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;
        final notices = controller.driverTools['announcements'] as List? ?? [];
        Widget row(String label, dynamic value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(child: KText(label, color: KiloColors.muted)),
              Flexible(
                child: KText(
                  value?.toString().isNotEmpty == true ? value.toString() : '—',
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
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
                const SizedBox(height: 24),
                KText(section, size: 32, weight: FontWeight.w800),
                const SizedBox(height: 20),
                if (section == 'Profile') ...[
                  Center(
                    child: CircleAvatar(
                      radius: 52,
                      backgroundColor: KiloColors.raised,
                      backgroundImage: controller.driverPhoto == null
                          ? null
                          : MemoryImage(controller.driverPhoto!),
                      child: controller.driverPhoto == null
                          ? const KIcon(
                              KSymbol.driver,
                              size: 42,
                              color: KiloColors.amber,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 18),
                  KText(
                    settings['driver_name']?.toString() ?? 'Driver',
                    size: 24,
                    weight: FontWeight.w800,
                  ),
                  row('Phone number', settings['phone']),
                  row('Address', settings['address']),
                  const Divider(),
                  const KText(
                    'Vehicle information',
                    size: 20,
                    weight: FontWeight.w700,
                  ),
                  row('Car Model', settings['vehicle_model']),
                  row('Car Type', settings['car_type']),
                  row('License Number', settings['registration']),
                ],
                if (section == 'Announcements') ...[
                  KButton('Refresh', onTap: controller.refreshTools),
                  const SizedBox(height: 12),
                  for (final notice in notices) ...[
                    KText(
                      notice['title']?.toString() ?? '',
                      size: 19,
                      weight: FontWeight.w700,
                    ),
                    KText(notice['message']?.toString() ?? ''),
                    if (notice['read_at'] == null)
                      KButton(
                        'Mark as read',
                        onTap: () =>
                            controller.readAnnouncement(intValue(notice['id'])),
                      ),
                    const Divider(),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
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
