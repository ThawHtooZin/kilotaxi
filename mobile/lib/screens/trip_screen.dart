import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../data/models.dart';
import '../meter/meter_controller.dart';
import '../services/receipt_service.dart';
import 'route_map.dart';
import 'ui.dart';

final receiptService = ReceiptService();

class TripScreen extends StatelessWidget {
  final MeterController controller;
  final TripRecord trip;
  final bool allowDelete;
  const TripScreen({
    super.key,
    required this.controller,
    required this.trip,
    this.allowDelete = false,
  });

  Future<bool> _preview(BuildContext context, {bool allowPrint = true}) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Receipt preview'),
            content: SingleChildScrollView(
              child: SelectableText(
                receiptService.text(trip, controller.settings),
                style: const TextStyle(fontFamily: 'monospace'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Close'),
              ),
              if (allowPrint)
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(tr(controller, 'Print receipt')),
                ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final amounts = trip.breakdown;
    final date = DateFormat('dd MMM yyyy, HH:mm');
    String t(String value) => tr(controller, value);
    return Scaffold(
      appBar: AppBar(
        title: Text(t(allowDelete ? 'Trip details' : 'Trip summary')),
        actions: [
          if (allowDelete)
            IconButton(
              tooltip: t('Delete'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () => runAction(context, () async {
                if (await confirmAction(
                  context,
                  t('Delete trip?'),
                  'This removes the trip from this phone.',
                  t('Delete'),
                )) {
                  await controller.deleteTrip(trip);
                  if (context.mounted) Navigator.pop(context);
                }
              }),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    t(
                      trip.status == TripStatus.cancelled
                          ? 'Status'
                          : 'Total fare',
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    trip.status == TripStatus.cancelled
                        ? t('Cancelled')
                        : '${mmk(trip.total)} MMK',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  InfoRow('Started', date.format(trip.startedAt.toLocal())),
                  if (trip.endedAt != null)
                    InfoRow('Finished', date.format(trip.endedAt!.toLocal())),
                  InfoRow(t('Distance'), distance(trip.distanceMeters)),
                  InfoRow(t('Duration'), duration(trip.activeMs)),
                  InfoRow(t('Waiting'), duration(trip.waitingMs)),
                  InfoRow('Fare preset', trip.fare.name),
                  if (trip.status != TripStatus.cancelled) ...[
                    const Divider(),
                    InfoRow(
                      t('Base fare'),
                      '${mmk(amounts['base_mmk'] as int)} MMK',
                    ),
                    InfoRow(
                      t('Distance charge'),
                      '${mmk(amounts['distance_mmk'] as int)} MMK',
                    ),
                    InfoRow(
                      t('Waiting charge'),
                      '${mmk(amounts['waiting_mmk'] as int)} MMK',
                    ),
                    for (final extra in trip.extras)
                      InfoRow(
                        extra['label'] as String,
                        '${mmk(intValue(extra['amount']))} MMK',
                      ),
                    if ((amounts['adjustment_mmk'] as int) > 0)
                      InfoRow(
                        t('Fare adjustment'),
                        '${mmk(amounts['adjustment_mmk'] as int)} MMK',
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(t('Route map'), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          RouteMap(points: trip.points),
          const SizedBox(height: 16),
          if (trip.status != TripStatus.cancelled) ...[
            FilledButton.icon(
              icon: const Icon(Icons.share),
              label: Text(t('Share receipt')),
              onPressed: () => runAction(context, () async {
                await SharePlus.instance.share(
                  ShareParams(
                    text: receiptService.text(trip, controller.settings),
                  ),
                );
              }),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.print_outlined),
              label: Text(t('Print receipt')),
              onPressed: () => runAction(context, () async {
                if (!await _preview(context)) return;
                await receiptService.printText(
                  receiptService.text(trip, controller.settings),
                  controller.settings,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Receipt sent to printer.')),
                  );
                }
              }),
            ),
            TextButton.icon(
              onPressed: () => _preview(context, allowPrint: false),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Receipt preview'),
            ),
          ],
        ],
      ),
    );
  }
}
