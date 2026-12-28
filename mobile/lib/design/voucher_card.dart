import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../meter/meter_controller.dart';
import 'kilo_locale.dart';
import 'trace_map.dart';

class VoucherCard extends StatelessWidget {
  final TripRecord trip;
  final MeterController controller;
  const VoucherCard({super.key, required this.trip, required this.controller});

  static const ink = Color(0xff17232c);
  static const muted = Color(0xff52616b);
  static const line = Color(0xffd4dce2);

  Widget _text(
    BuildContext context,
    String value, {
    double size = 15,
    bool bold = false,
    Color color = ink,
  }) => Text(
    KiloLocale.translate(context, value),
    style: TextStyle(
      inherit: false,
      color: color,
      fontSize: size,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      height: 1.35,
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final settings = controller.settings;
      final amounts = trip.breakdown;
      final number = NumberFormat.decimalPattern('en_US');
      String mmk(int value) => '${number.format(value)} MMK';
      final date = DateFormat('dd MMM yyyy · HH:mm');
      String location(TripPoint point) =>
          '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
      final details = <(String, String)>[
        ('Driver', settings['driver_name']?.toString() ?? '—'),
        (
          'Registration',
          settings['registration']?.toString().trim().isNotEmpty == true
              ? settings['registration'].toString()
              : '—',
        ),
        ('Start time', date.format(trip.startedAt.toLocal())),
        (
          'End time',
          trip.endedAt == null ? '—' : date.format(trip.endedAt!.toLocal()),
        ),
        ('Distance', '${(trip.distanceMeters / 1000).toStringAsFixed(2)} km'),
        (
          'Duration',
          '${trip.activeMs ~/ 60000} min ${(trip.activeMs ~/ 1000) % 60} sec',
        ),
      ];
      final charges = <(String, int)>[
        ('Base fare', intValue(amounts['base_mmk'])),
        ('Distance charge', intValue(amounts['distance_mmk'])),
        if (intValue(amounts['waiting_mmk']) > 0)
          ('Waiting charge', intValue(amounts['waiting_mmk'])),
        if (intValue(amounts['time_mmk']) > 0)
          ('Time charges', intValue(amounts['time_mmk'])),
        for (final extra in trip.extras)
          (extra['label'] as String, intValue(extra['amount'])),
        if (intValue(amounts['adjustment_mmk']) > 0)
          ('Rounding or minimum fare', intValue(amounts['adjustment_mmk'])),
      ];
      Widget row(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _text(context, label, color: muted)),
            const SizedBox(width: 12),
            Flexible(flex: 2, child: _text(context, value, bold: bold)),
          ],
        ),
      );
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ColoredBox(
          color: const Color(0xfff8fafb),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: const Color(0xff75c3fa),
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ClipOval(
                      child: Image.asset(
                        'assets/branding/brother_kilo.jpg',
                        width: 46,
                        height: 46,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _text(
                        context,
                        '528 BROTHER KILO TAXI',
                        size: 18,
                        bold: true,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              for (final item in details.take(2))
                                row(item.$1, item.$2),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 74,
                            height: 88,
                            child: controller.driverPhoto == null
                                ? const ColoredBox(
                                    color: Color(0xffdce8f0),
                                    child: Icon(
                                      Icons.person_outline,
                                      color: muted,
                                      size: 38,
                                    ),
                                  )
                                : Image.memory(
                                    controller.driverPhoto!,
                                    fit: BoxFit.cover,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    for (final item in details.skip(2)) row(item.$1, item.$2),
                    if (trip.points.isNotEmpty) ...[
                      row('Start location', location(trip.points.first)),
                      row('End location', location(trip.points.last)),
                    ],
                    const Divider(color: line, height: 22),
                    if (trip.status == TripStatus.completed) ...[
                      for (final charge in charges)
                        row(charge.$1, mmk(charge.$2)),
                      const Divider(color: line, height: 22),
                      row('Total fare', mmk(trip.total), bold: true),
                      const Divider(color: line, height: 22),
                    ],
                    _text(context, 'Recorded route', bold: true, size: 17),
                    const SizedBox(height: 10),
                    KTraceMap(
                      points: trip.points,
                      height: 260,
                      tileTemplate: controller.tileTemplate,
                      attribution: controller.tileAttribution,
                      attributionUrl: controller.tileAttributionUrl,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
