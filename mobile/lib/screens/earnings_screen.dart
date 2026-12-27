import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../data/models.dart';
import '../meter/meter_controller.dart';
import 'ui.dart';

class EarningsScreen extends StatefulWidget {
  final MeterController controller;
  const EarningsScreen({super.key, required this.controller});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  String period = 'Today';
  DateTimeRange? custom;
  bool refreshFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(refresh());
  }

  Future<void> refresh() async {
    final ok = await widget.controller.refreshHistory();
    if (mounted) setState(() => refreshFailed = !ok);
  }

  DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

  Future<void> _custom() async {
    final now = DateTime.now();
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: custom,
    );
    if (result != null && mounted) {
      setState(() {
        custom = result;
        period = 'Custom';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    String t(String s) => tr(controller, s);
    final now = _day(DateTime.now());
    DateTime start = now;
    DateTime end = DateTime(now.year, now.month, now.day + 1);
    if (period == 'Week') {
      start = DateTime(now.year, now.month, now.day - now.weekday + 1);
    }
    if (period == 'Month') start = DateTime(now.year, now.month);
    if (period == 'Custom' && custom != null) {
      start = custom!.start;
      final last = custom!.end;
      end = DateTime(last.year, last.month, last.day + 1);
    }
    final trips = controller.trips.where((trip) {
      final date = trip.startedAt.toLocal();
      return trip.status == TripStatus.completed &&
          controller.ownsTrip(trip) &&
          !date.isBefore(start) &&
          date.isBefore(end);
    }).toList();
    final revenue = trips.fold<int>(0, (sum, trip) => sum + trip.total);
    final meters = trips.fold<double>(
      0,
      (sum, trip) => sum + trip.distanceMeters,
    );
    final time = trips.fold<int>(0, (sum, trip) => sum + trip.activeMs);
    final hours = period == 'Today';
    final dayCount = math.max(
      1,
      DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays,
    );
    final step = math.max(1, (dayCount / 31).ceil());
    final count = hours ? 24 : (dayCount / step).ceil();
    final buckets = List<int>.filled(count, 0);
    for (final trip in trips) {
      final date = trip.startedAt.toLocal();
      final index = hours
          ? date.hour
          : (DateTime.utc(date.year, date.month, date.day)
                    .difference(
                      DateTime.utc(start.year, start.month, start.day),
                    )
                    .inDays ~/
                step);
      if (index >= 0 && index < buckets.length) buckets[index] += trip.total;
    }
    final maxValue = buckets.fold<int>(1, math.max);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextButton.icon(
          onPressed: controller.refreshingHistory ? null : refresh,
          icon: const Icon(Icons.refresh),
          label: Text(t('Refresh')),
        ),
        if (controller.refreshingHistory) const LinearProgressIndicator(),
        if (refreshFailed)
          Text(t('Could not load history. Check your connection and retry.')),
        Wrap(
          spacing: 8,
          children: [
            for (final p in ['Today', 'Week', 'Month', 'Custom'])
              ChoiceChip(
                label: Text(t(p)),
                selected: period == p,
                onSelected: (_) {
                  if (p == 'Custom') {
                    _custom();
                  } else {
                    setState(() => period = p);
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  t('Total revenue'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '${mmk(revenue)} MMK',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Divider(height: 30),
                InfoRow(t('Trips'), trips.length.toString()),
                InfoRow(t('Distance'), distance(meters)),
                InfoRow(t('Duration'), duration(time)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Revenue chart'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 150,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < buckets.length; i++)
                        Expanded(
                          child: Tooltip(
                            message:
                                '${hours ? '${i.toString().padLeft(2, '0')}:00' : DateFormat('dd MMM').format(DateTime(start.year, start.month, start.day + i * step))}\n${mmk(buckets[i])} MMK',
                            child: FractionallySizedBox(
                              heightFactor: math.max(
                                .015,
                                buckets[i] / maxValue,
                              ),
                              widthFactor: .7,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(hours ? '00:00' : DateFormat('dd MMM').format(start)),
                    Text(
                      hours
                          ? '23:00'
                          : DateFormat(
                              'dd MMM',
                            ).format(end.subtract(const Duration(days: 1))),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
