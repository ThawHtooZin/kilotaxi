import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../meter/meter_controller.dart';
import 'ui.dart';

class PassengerScreen extends StatefulWidget {
  final MeterController controller;
  const PassengerScreen({super.key, required this.controller});

  @override
  State<PassengerScreen> createState() => _PassengerScreenState();
}

class _PassengerScreenState extends State<PassengerScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.refreshFleet(silent: true);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final phone = (controller.settings['hotline'] as String? ?? '').trim();
      return Scaffold(
        appBar: AppBar(title: Text(tr(controller, 'Passenger screen'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr(controller, 'Taxi hotline'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (phone.isEmpty)
                  Text(tr(controller, 'Hotline not configured'))
                else ...[
                  Text(
                    phone,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    icon: const Icon(Icons.phone),
                    label: Text(tr(controller, 'Call taxi')),
                    onPressed: () => runAction(context, () async {
                      final uri = Uri(
                        scheme: 'tel',
                        path: phone.replaceAll(RegExp(r'[^+0-9]'), ''),
                      );
                      if (!await launchUrl(uri)) {
                        throw Exception('Could not open the phone dialer.');
                      }
                    }),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}
