import 'package:flutter/material.dart';
import '../meter/meter_controller.dart';
import 'route_map.dart';
import 'trip_screen.dart';
import 'ui.dart';

class MeterScreen extends StatelessWidget {
  final MeterController controller;
  const MeterScreen({super.key, required this.controller});

  Future<void> _charge(BuildContext context) async {
    final label = TextEditingController();
    final amount = TextEditingController();
    final form = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr(controller, 'Additional charge')),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: label,
                maxLength: 100,
                decoration: InputDecoration(labelText: tr(controller, 'Label')),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter a label' : null,
              ),
              TextFormField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr(controller, 'Amount (MMK)'),
                ),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n == null || n <= 0 || n > 10000000
                      ? 'Enter a valid amount'
                      : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr(controller, 'Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: Text(tr(controller, 'Add')),
          ),
        ],
      ),
    );
    if (result == true && context.mounted) {
      await runAction(
        context,
        () => controller.addCharge(label.text, int.parse(amount.text)),
      );
    }
    label.dispose();
    amount.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trip = controller.active;
    final colors = Theme.of(context).colorScheme;
    String t(String value) => tr(controller, value);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t('Total fare'),
                      style: TextStyle(
                        color: colors.onPrimary.withValues(alpha: .8),
                        fontSize: 16,
                      ),
                    ),
                  ),
                  GroupLogo(controller.settings['group_logo'] as String? ?? ''),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${mmk(trip?.total ?? controller.selectedFare.initialTotal)} MMK',
                style: TextStyle(
                  color: colors.onPrimary,
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                (trip?.fare ?? controller.selectedFare).name,
                style: TextStyle(
                  color: colors.onPrimary.withValues(alpha: .85),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                InfoRow(t('Distance'), distance(trip?.distanceMeters ?? 0)),
                InfoRow(t('Duration'), duration(trip?.activeMs ?? 0)),
                InfoRow(t('Waiting'), duration(trip?.waitingMs ?? 0)),
                InfoRow(
                  t('Speed'),
                  controller.speedKph == null
                      ? '—'
                      : '${controller.speedKph!.toStringAsFixed(1)} km/h',
                ),
                const Divider(),
                InfoRow(t('GPS status'), t(controller.gpsStatus)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (trip == null)
          FilledButton.icon(
            onPressed: () => runAction(context, controller.start),
            icon: const Icon(Icons.play_arrow),
            label: Text(t('Start trip')),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => runAction(
                    context,
                    controller.running ? controller.pause : controller.resume,
                  ),
                  icon: Icon(
                    controller.running ? Icons.pause : Icons.play_arrow,
                  ),
                  label: Text(t(controller.running ? 'Pause' : 'Resume')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _charge(context),
                  icon: const Icon(Icons.add),
                  label: Text(t('Additional charge')),
                ),
              ),
            ],
          ),
          FilledButton.icon(
            onPressed: () => runAction(context, () async {
              if (!await confirmAction(
                context,
                t('Finish trip?'),
                'Save this completed trip?',
                t('Finish'),
              )) {
                return;
              }
              final finished = await controller.finish();
              if (context.mounted) {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        TripScreen(controller: controller, trip: finished),
                  ),
                );
              }
            }),
            icon: const Icon(Icons.flag_outlined),
            label: Text(t('Finish')),
          ),
          TextButton(
            onPressed: () => runAction(context, () async {
              if (await confirmAction(
                context,
                t('Cancel this trip?'),
                'The trip will be discarded.',
                t('Cancel'),
              )) {
                await controller.cancel();
              }
            }),
            child: Text(t('Cancel trip')),
          ),
          const SizedBox(height: 16),
          Text(t('Route map'), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          RouteMap(points: trip.points, live: true, listenable: controller),
        ],
      ],
    );
  }
}
