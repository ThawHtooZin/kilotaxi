import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../data/models.dart';
import '../meter/meter_controller.dart';
import '../services/receipt_image.dart';
import 'route_map.dart';
import 'ui.dart';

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
                    if (intValue(amounts['time_mmk']) > 0)
                      InfoRow(
                        'Time charges',
                        '${mmk(intValue(amounts['time_mmk']))} MMK',
                      ),
                    if ((amounts['adjustment_mmk'] as int) > 0)
                      InfoRow(
                        t(
                          trip.fare.usesWaitingMinutes ||
                                  trip.fare.usesWaitingBlocks
                              ? 'Rounding'
                              : 'Rounding or minimum fare',
                        ),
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
          Row(
            children: [
              if (trip.status != TripStatus.cancelled) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.share),
                    label: Text(t('Share receipt')),
                    onPressed: () => runAction(
                      context,
                      () => shareTripReceipt(
                        context,
                        trip,
                        controller.settings,
                        driverPhoto: controller.driverPhoto,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(t('Done')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
