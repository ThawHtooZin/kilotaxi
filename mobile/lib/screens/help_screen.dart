import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../meter/meter_controller.dart';
import 'settings_forms.dart';
import 'ui.dart';

class HelpScreen extends StatelessWidget {
  final MeterController controller;
  const HelpScreen({super.key, required this.controller});

  Future<void> _contact(BuildContext context) async {
    final values = await SettingsForm.show(context, 'Support contact', [
      SettingField(
        'support_contact',
        'Email or phone',
        controller.settings['support_contact'] as String? ?? '',
      ),
    ]);
    if (values != null) await controller.updateSettings(values);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final contact = controller.settings['support_contact'] as String? ?? '';
      return Scaffold(
        appBar: AppBar(title: Text(tr(controller, 'Help & about'))),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Using the meter',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose a fare preset in Settings before starting. Start a trip and allow location access. '
              'Pause to stop charges, resume to continue, and finish to save the trip. '
              'History lets you review and share receipts. Earnings shows totals for a selected period.',
            ),
            const Divider(height: 32),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.support_agent),
              title: const Text('Support contact'),
              subtitle: Text(
                contact.isEmpty ? 'No contact configured' : contact,
              ),
              onTap: () => runAction(context, () => _contact(context)),
              trailing: const Icon(Icons.edit_outlined),
            ),
            if (contact.isNotEmpty)
              TextButton(
                onPressed: () => runAction(context, () async {
                  final uri = contact.contains('@')
                      ? Uri(scheme: 'mailto', path: contact)
                      : Uri(
                          scheme: 'tel',
                          path: contact.replaceAll(RegExp(r'[^+0-9]'), ''),
                        );
                  if (!await launchUrl(uri)) {
                    throw Exception('Could not open the contact.');
                  }
                }),
                child: const Text('Open support contact'),
              ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.info_outline),
              title: Text('Kilo Taxi'),
              subtitle: Text('Version 1.0.0'),
            ),
            const ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Privacy'),
              children: [
                Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Trip routes and settings are stored on this phone. Pairing sends completed trip totals and driver information '
                    'to the configured fleet server. Coordinates are not sent to the fleet. Online map tiles are requested from OpenStreetMap.',
                  ),
                ),
              ],
            ),
            const ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Terms of service'),
              children: [
                Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Terms have not been published.'),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
