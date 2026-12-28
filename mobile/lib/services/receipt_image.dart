import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';

Future<void> shareTripReceipt(
  BuildContext context,
  TripRecord trip,
  Json settings,
) async {
  final amounts = trip.breakdown;
  final number = NumberFormat.decimalPattern('en_US');
  String mmk(num value) => '${number.format(value)} MMK';
  final rows = <(String, String)>[
    ('Date', DateFormat('dd MMM yyyy, HH:mm').format(trip.startedAt.toLocal())),
    ('Distance', '${(trip.distanceMeters / 1000).toStringAsFixed(2)} km'),
    (
      'Time',
      '${trip.activeMs ~/ 60000} min ${(trip.activeMs ~/ 1000) % 60} sec',
    ),
    ('Base fare', mmk(intValue(amounts['base_mmk']))),
    ('Distance charge', mmk(intValue(amounts['distance_mmk']))),
    ('Waiting charge', mmk(intValue(amounts['waiting_mmk']))),
    if (intValue(amounts['time_mmk']) > 0)
      ('Time charges', mmk(intValue(amounts['time_mmk']))),
    for (final extra in trip.extras)
      (extra['label'] as String, mmk(intValue(extra['amount']))),
    if (intValue(amounts['adjustment_mmk']) > 0)
      (
        trip.fare.usesWaitingBlocks ? 'Rounding' : 'Rounding or minimum fare',
        mmk(intValue(amounts['adjustment_mmk'])),
      ),
  ];
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(3);
  const width = 360.0;
  final height = 220.0 + rows.length * 34;
  const ink = Color(0xff17232c);
  const muted = Color(0xff566570);
  void text(
    String value,
    double x,
    double y,
    double maxWidth, {
    double size = 14,
    Color color = ink,
    FontWeight weight = FontWeight.w400,
    TextAlign align = TextAlign.left,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(fontSize: size, color: color, fontWeight: weight),
      ),
      textDirection: ui.TextDirection.ltr,
      textAlign: align,
      maxLines: 1,
      ellipsis: '…',
    )..layout(minWidth: maxWidth, maxWidth: maxWidth);
    painter.paint(canvas, Offset(x, y));
    painter.dispose();
  }

  canvas.drawRect(
    Rect.fromLTWH(0, 0, width, height),
    Paint()..color = const Color(0xffe9edf0),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(10, 10, 340, height - 20),
      const Radius.circular(16),
    ),
    Paint()..color = Colors.white,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(24, 24, 312, 5),
      const Radius.circular(2),
    ),
    Paint()..color = const Color(0xffffca57),
  );
  text('KILO TAXI', 24, 40, 312, size: 23, weight: FontWeight.w800);
  text('Trip receipt', 24, 70, 312, color: muted);
  var y = 104.0;
  for (final row in rows) {
    text(row.$1, 24, y, 148, color: muted);
    text(row.$2, 174, y, 162, weight: FontWeight.w600, align: TextAlign.right);
    y += 34;
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(24, y + 4, 312, 58),
      const Radius.circular(10),
    ),
    Paint()..color = const Color(0xffffca57),
  );
  text('Total', 36, y + 21, 90, size: 17, weight: FontWeight.w700);
  text(
    mmk(trip.total),
    128,
    y + 18,
    196,
    size: 21,
    weight: FontWeight.w800,
    align: TextAlign.right,
  );
  text('Thank you', 24, y + 76, 312, color: muted, align: TextAlign.center);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (width * 3).toInt(),
    (height * 3).toInt(),
  );
  picture.dispose();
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
