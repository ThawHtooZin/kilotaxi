import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../data/models.dart';
import '../meter/meter_controller.dart';
import 'trip_screen.dart';
import 'ui.dart';

class HistoryScreen extends StatefulWidget {
  final MeterController controller;
  const HistoryScreen({super.key, required this.controller});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String query = '';
  int statusFilter = 0;
  DateTimeRange? range;

  Future<void> _dates() async {
    final now = DateTime.now();
    final selection = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: range,
    );
    if (selection != null && mounted) setState(() => range = selection);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    String t(String s) => tr(controller, s);
    final date = DateFormat('dd MMM yyyy · HH:mm');
    final filtered = controller.trips.where((trip) {
      if (statusFilter == 1 && trip.status != TripStatus.completed ||
          statusFilter == 2 && trip.status != TripStatus.cancelled) {
        return false;
      }
      final local = trip.startedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (range != null &&
          (day.isBefore(range!.start) || day.isAfter(range!.end))) {
        return false;
      }
      final text = [
        trip.id,
        trip.fare.name,
        trip.total.toString(),
        date.format(local),
      ].join(' ').toLowerCase();
      return text.contains(query.trim().toLowerCase());
    }).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: t('Search trips'),
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (value) => setState(() => query = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(t(const ['All', 'Completed', 'Cancelled'][i])),
                  selected: statusFilter == i,
                  onSelected: (_) => setState(() => statusFilter = i),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _dates,
                icon: const Icon(Icons.date_range),
                label: Text(
                  range == null
                      ? t('All dates')
                      : '${DateFormat('dd MMM').format(range!.start)} – ${DateFormat('dd MMM').format(range!.end)}',
                ),
              ),
              if (range != null)
                IconButton(
                  tooltip: t('Clear'),
                  onPressed: () => setState(() => range = null),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(child: Text(t('No trips yet')))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final trip = filtered[index];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: const Icon(Icons.local_taxi_outlined),
                        ),
                        title: Text(
                          trip.status == TripStatus.cancelled
                              ? t('Cancelled')
                              : '${mmk(trip.total)} MMK',
                        ),
                        subtitle: Text(
                          '${date.format(trip.startedAt.toLocal())}\n${distance(trip.distanceMeters)} · ${duration(trip.activeMs)}',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => runAction(context, () async {
                          await controller.loadPoints(trip);
                          if (context.mounted) {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => TripScreen(
                                  controller: controller,
                                  trip: trip,
                                  allowDelete: true,
                                ),
                              ),
                            );
                          }
                        }),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
