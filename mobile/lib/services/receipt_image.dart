import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import '../design/kilo_locale.dart';
import '../design/kilo_ui.dart';

Future<void> shareTripReceipt(
  BuildContext context,
  TripRecord trip,
  Json settings, {
  Uint8List? driverPhoto,
  Uint8List? routeImage,
}) async {
  final amounts = trip.breakdown;
  final number = NumberFormat.decimalPattern('en_US');
  String tr(String value) =>
      KiloLocale.translateFor(settings['language'] as String?, value);
  String present(Object? value) =>
      value == null || value.toString().trim().isEmpty ? '—' : value.toString();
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
  final charges = <(String, int)>[
    ('Base fare', intValue(amounts['base_mmk'])),
    ('Travel distance', intValue(amounts['distance_mmk'])),
    if (intValue(amounts['waiting_mmk']) > 0)
      ('Waiting charge', intValue(amounts['waiting_mmk'])),
    if (intValue(amounts['time_mmk']) > 0)
      ('Time charges', intValue(amounts['time_mmk'])),
    ('Additional charge', intValue(amounts['extras_mmk'])),
    if (intValue(amounts['adjustment_mmk']) > 0)
      ('Fare adjustment', intValue(amounts['adjustment_mmk'])),
  ];
  final logoBytes = await rootBundle.load('assets/branding/brother_kilo.jpg');
  final codec = await ui.instantiateImageCodec(logoBytes.buffer.asUint8List());
  final logo = (await codec.getNextFrame()).image;
  codec.dispose();
  ui.Image? photo;
  if (driverPhoto != null) {
    try {
      final photoCodec = await ui.instantiateImageCodec(driverPhoto);
      photo = (await photoCodec.getNextFrame()).image;
      photoCodec.dispose();
    } catch (_) {}
  }
  ui.Image? route;
  if (routeImage != null) {
    final routeCodec = await ui.instantiateImageCodec(routeImage);
    route = (await routeCodec.getNextFrame()).image;
    routeCodec.dispose();
  }
  TextPainter painter(
    String value,
    double width,
    Color color,
    double size,
    FontWeight weight, {
    TextAlign align = TextAlign.left,
  }) => TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: weight,
        height: 1.3,
      ),
    ),
    textDirection: ui.TextDirection.ltr,
    textAlign: align,
  )..layout(minWidth: width, maxWidth: width);

  const width = 420.0;
  const margin = 22.0;
  final rows = <(TextPainter, TextPainter, double, double)>[];
  for (var i = 0; i < details.length; i++) {
    final photoSpace = photo != null && i < 3 ? 76.0 : 0.0;
    final valueWidth = width - margin * 2 - 120 - 8 - photoSpace;
    final left = painter(
      tr(details[i].$1),
      120,
      KiloColors.muted,
      15,
      FontWeight.w400,
    );
    final right = painter(
      details[i].$2,
      valueWidth,
      KiloColors.text,
      15,
      FontWeight.w500,
    );
    rows.add((left, right, math.max(left.height, right.height) + 8, 150));
  }
  final detailHeight = rows.fold<double>(0, (sum, row) => sum + row.$3);
  final chargeRows = <(TextPainter, TextPainter, double)>[];
  if (trip.status == TripStatus.completed) {
    for (final charge in charges) {
      final title = charge.$1 == 'Travel distance'
          ? '${tr(charge.$1)} (${(trip.distanceMeters / 1000).toStringAsFixed(2)} km)'
          : tr(charge.$1);
      final left = painter(title, 285, KiloColors.muted, 15, FontWeight.w400);
      final right = painter(
        number.format(charge.$2),
        85,
        KiloColors.text,
        15,
        FontWeight.w600,
        align: TextAlign.right,
      );
      chargeRows.add((left, right, math.max(left.height, right.height) + 8));
    }
  }
  final chargeHeight = chargeRows.fold<double>(0, (sum, row) => sum + row.$3);
  final routeHeight = route == null
      ? 0.0
      : math.min(260.0, 376 * route.height / route.width);
  final height =
      92.0 +
      math.max(detailHeight, photo == null ? 0 : 86) +
      18 +
      chargeHeight +
      (trip.status == TripStatus.completed ? 64 : 30) +
      (route == null ? 0 : routeHeight + 45);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(3);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width, height),
    Paint()..color = KiloColors.background,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 8, width - 16, height - 16),
      const Radius.circular(16),
    ),
    Paint()..color = KiloColors.surface,
  );
  void drawText(
    String value,
    double x,
    double y,
    double w,
    Color color,
    double size,
    FontWeight weight,
  ) {
    final p = painter(value, w, color, size, weight);
    p.paint(canvas, Offset(x, y));
    p.dispose();
  }

  void drawImage(ui.Image image, Rect dest) {
    final crop = math.min(image.width, image.height).toDouble();
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(dest, const Radius.circular(9)));
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(
        (image.width - crop) / 2,
        (image.height - crop) / 2,
        crop,
        crop,
      ),
      dest,
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.restore();
  }

  void line(double y) => canvas.drawLine(
    Offset(margin, y),
    Offset(width - margin, y),
    Paint()
      ..color = KiloColors.line
      ..strokeWidth = 1,
  );
  drawImage(logo, const Rect.fromLTWH(22, 22, 48, 48));
  drawText(
    '528 BROTHER KILO TAXI',
    82,
    30,
    310,
    KiloColors.text,
    19,
    FontWeight.w800,
  );
  line(82);
  if (photo != null) drawImage(photo, const Rect.fromLTWH(320, 92, 76, 82));
  var y = 92.0;
  for (final row in rows) {
    row.$1.paint(canvas, Offset(margin, y));
    row.$2.paint(canvas, Offset(margin + 128, y));
    y += row.$3;
    row.$1.dispose();
    row.$2.dispose();
  }
  y = math.max(y, photo == null ? y : 178);
  line(y + 3);
  y += 13;
  for (final row in chargeRows) {
    row.$1.paint(canvas, Offset(margin, y));
    row.$2.paint(canvas, Offset(width - margin - 85, y));
    y += row.$3;
    row.$1.dispose();
    row.$2.dispose();
  }
  if (trip.status == TripStatus.completed) {
    line(y + 2);
    drawText(
      tr('Total fare'),
      margin,
      y + 13,
      150,
      KiloColors.text,
      17,
      FontWeight.w700,
    );
    final total = painter(
      '${number.format(trip.total)} MMK',
      205,
      KiloColors.amber,
      22,
      FontWeight.w800,
      align: TextAlign.right,
    );
    total.paint(canvas, Offset(width - margin - 205, y + 9));
    total.dispose();
    y += 64;
  } else {
    y += 30;
  }
  if (route != null) {
    drawText(
      tr('Recorded route'),
      margin,
      y,
      376,
      KiloColors.text,
      16,
      FontWeight.w700,
    );
    final displayWidth = math.min(
      376.0,
      routeHeight * route.width / route.height,
    );
    final destination = Rect.fromLTWH(
      (width - displayWidth) / 2,
      y + 28,
      displayWidth,
      routeHeight,
    );
    canvas.drawImageRect(
      route,
      Rect.fromLTWH(0, 0, route.width.toDouble(), route.height.toDouble()),
      destination,
      Paint()..filterQuality = FilterQuality.high,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (width * 3).toInt(),
    (height * 3).toInt(),
  );
  picture.dispose();
  logo.dispose();
  photo?.dispose();
  route?.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (data == null) throw StateError('Could not create receipt image.');
  if (!context.mounted) return;
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(data.buffer.asUint8List(), mimeType: 'image/png')],
      fileNameOverrides: ['kilo-taxi-receipt.png'],
      sharePositionOrigin: box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size,
    ),
  );
}
