import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../meter/meter_controller.dart';
import 'kilo_locale.dart';
import 'kilo_ui.dart';
import 'trace_map.dart';

class VoucherCard extends StatelessWidget {
  final TripRecord trip;
  final MeterController controller;
  final GlobalKey? routeBoundaryKey;
  const VoucherCard({
    super.key,
    required this.trip,
    required this.controller,
    this.routeBoundaryKey,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final settings = controller.settings;
      final amounts = trip.breakdown;
      final number = NumberFormat.decimalPattern('en_US');
      String mmk(int value) => number.format(value);
      String present(Object? value) =>
          value == null || value.toString().trim().isEmpty
          ? '—'
          : value.toString();
      final date = DateFormat('dd-MMM-yyyy hh:mm a', 'en_US');
      String time(DateTime value) => date
          .format(value.toLocal())
          .replaceAll(' AM', ' am')
          .replaceAll(' PM', ' pm');
      final details = <(String, String)>[
        ('Driver', present(settings['driver_name'])),
        ('Car license', present(settings['registration'])),
        ('Start location', present(trip.startLocality)),
        ('End location', present(trip.endLocality)),
        ('Start time', time(trip.startedAt)),
        ('End time', trip.endedAt == null ? '—' : time(trip.endedAt!)),
        (
          'Highest speed',
          trip.maxSpeedKph == null ? '—' : '${trip.maxSpeedKph!.round()} km/h',
        ),
      ];
      final distance = (trip.distanceMeters / 1000).toStringAsFixed(2);
      Widget label(
        String value, {
        bool bold = false,
        Color color = KiloColors.muted,
      }) => Text(
        KiloLocale.translate(context, value),
        style: TextStyle(
          inherit: false,
          fontSize: 15,
          height: 1.35,
          color: color,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      );
      Widget valueText(
        String value, {
        bool bold = false,
        Color color = KiloColors.text,
        TextAlign align = TextAlign.left,
      }) => Text(
        value,
        textAlign: align,
        style: TextStyle(
          inherit: false,
          fontSize: 15,
          height: 1.35,
          color: color,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      );
      Widget detail((String, String) item) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: label(item.$1)),
            const SizedBox(width: 8),
            Expanded(flex: 3, child: valueText(item.$2)),
          ],
        ),
      );
      Widget charge(
        String title,
        int amount, {
        bool total = false,
        String? suffix,
      }) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: label(
                      title,
                      bold: total,
                      color: total ? KiloColors.text : KiloColors.muted,
                    ),
                  ),
                  if (suffix != null) Flexible(child: valueText(' $suffix')),
                ],
              ),
            ),
            const SizedBox(width: 8),
            valueText(
              total ? '${mmk(amount)} MMK' : mmk(amount),
              bold: total,
              color: total ? KiloColors.amber : KiloColors.text,
              align: TextAlign.right,
            ),
          ],
        ),
      );
      const divider = Divider(color: KiloColors.line, height: 18);
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: ColoredBox(
          color: KiloColors.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: KiloColors.raised,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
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
                    const Expanded(
                      child: KText(
                        '528 BROTHER KILO TAXI',
                        size: 17,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              for (final item in details.take(3)) detail(item),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: SizedBox(
                            width: 68,
                            height: 80,
                            child: controller.driverPhoto == null
                                ? const ColoredBox(
                                    color: KiloColors.raised,
                                    child: Icon(
                                      Icons.person_outline,
                                      color: KiloColors.muted,
                                      size: 36,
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
                    for (final item in details.skip(3)) detail(item),
                    divider,
                    if (trip.status == TripStatus.completed) ...[
                      charge('Base fare', intValue(amounts['base_mmk'])),
                      charge(
                        'Travel distance',
                        intValue(amounts['distance_mmk']),
                        suffix: '($distance km)',
                      ),
                      if (intValue(amounts['waiting_mmk']) > 0)
                        charge(
                          'Waiting charge',
                          intValue(amounts['waiting_mmk']),
                        ),
                      if (intValue(amounts['time_mmk']) > 0)
                        charge('Time charges', intValue(amounts['time_mmk'])),
                      charge(
                        'Additional charge',
                        intValue(amounts['extras_mmk']),
                      ),
                      if (intValue(amounts['adjustment_mmk']) > 0)
                        charge(
                          'Fare adjustment',
                          intValue(amounts['adjustment_mmk']),
                        ),
                      divider,
                      charge('Total fare', trip.total, total: true),
                      divider,
                    ],
                    const KText(
                      'Recorded route',
                      size: 16,
                      weight: FontWeight.w700,
                    ),
                    const SizedBox(height: 8),
                    RepaintBoundary(
                      key: routeBoundaryKey,
                      child: KTraceMap(
                        points: trip.points,
                        height: 260,
                        tileTemplate: controller.tileTemplate,
                        attribution: controller.tileAttribution,
                        attributionUrl: controller.tileAttributionUrl,
                      ),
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
