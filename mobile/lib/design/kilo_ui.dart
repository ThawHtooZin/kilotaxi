import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'kilo_locale.dart';

abstract final class KiloColors {
  static const background = Color(0xff101820);
  static const surface = Color(0xff19242e);
  static const raised = Color(0xff202e39);
  static const line = Color(0xff30404d);
  static const text = Color(0xfff4f7f8);
  static const muted = Color(0xffa0afbc);
  static const amber = Color(0xffffca57);
  static const ink = Color(0xff151b20);
  static const green = Color(0xff60d8a5);
  static const red = Color(0xffff847a);
}

class KText extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final FontWeight weight;
  final double? spacing;
  final bool numeric;
  final TextAlign? align;
  const KText(
    this.text, {
    super.key,
    this.size = 15,
    this.color = KiloColors.text,
    this.weight = FontWeight.w400,
    this.spacing,
    this.numeric = false,
    this.align,
  });

  @override
  Widget build(BuildContext context) => Text(
    KiloLocale.translate(context, text),
    textAlign: align,
    style: TextStyle(
      inherit: false,
      color: color,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: 1.25,
      fontFeatures: numeric ? const [FontFeature.tabularFigures()] : null,
    ),
  );
}

enum KSymbol {
  taxi,
  driver,
  customer,
  phone,
  arrow,
  back,
  lock,
  eye,
  clock,
  pin,
  route,
  plus,
  money,
  stop,
  history,
  logout,
  gauge,
  check,
  close,
  crosshair,
  pause,
  menu,
}

class KIcon extends StatelessWidget {
  final KSymbol symbol;
  final double size;
  final Color color;
  const KIcon(
    this.symbol, {
    super.key,
    this.size = 24,
    this.color = KiloColors.text,
  });

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _SymbolPainter(symbol, color)),
  );
}

class _SymbolPainter extends CustomPainter {
  final KSymbol symbol;
  final Color color;
  _SymbolPainter(this.symbol, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x, double y, double a, double b) =>
        canvas.drawLine(Offset(x, y), Offset(a, b), paint);
    void circle(double x, double y, double r) =>
        canvas.drawCircle(Offset(x, y), r, paint);
    void box(double x, double y, double w, double h, double r) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          paint,
        );
    void path(List<Offset> points, {bool close = false}) {
      final p = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        p.lineTo(point.dx, point.dy);
      }
      if (close) p.close();
      canvas.drawPath(p, paint);
    }

    switch (symbol) {
      case KSymbol.taxi:
        path(const [
          Offset(4, 12),
          Offset(7, 6),
          Offset(17, 6),
          Offset(20, 12),
        ]);
        box(3, 12, 18, 7, 2);
        line(6, 19, 6, 21);
        line(18, 19, 18, 21);
        line(6, 15, 8, 15);
        line(16, 15, 18, 15);
        path(const [Offset(9, 6), Offset(10, 3), Offset(14, 3), Offset(15, 6)]);
      case KSymbol.driver:
        circle(12, 7, 3.3);
        final p = Path()
          ..moveTo(4, 21)
          ..cubicTo(4, 15, 7, 12, 12, 12)
          ..cubicTo(17, 12, 20, 15, 20, 21);
        canvas.drawPath(p, paint);
        line(8, 21, 16, 21);
      case KSymbol.customer:
        box(3, 5, 18, 14, 3);
        line(7, 9, 11, 9);
        line(7, 13, 15, 13);
        line(17, 9, 18, 9);
      case KSymbol.phone:
        final p = Path()
          ..moveTo(7, 3)
          ..lineTo(10, 7)
          ..lineTo(8, 10)
          ..quadraticBezierTo(11, 16, 15, 16)
          ..lineTo(17, 13)
          ..lineTo(21, 16)
          ..quadraticBezierTo(21, 21, 17, 21)
          ..quadraticBezierTo(6, 18, 3, 7)
          ..quadraticBezierTo(3, 3, 7, 3)
          ..close();
        canvas.drawPath(p, paint);
      case KSymbol.arrow:
        line(4, 12, 20, 12);
        path(const [Offset(14, 6), Offset(20, 12), Offset(14, 18)]);
      case KSymbol.back:
        line(20, 12, 4, 12);
        path(const [Offset(10, 6), Offset(4, 12), Offset(10, 18)]);
      case KSymbol.lock:
        box(5, 10, 14, 11, 2);
        final p = Path()
          ..moveTo(8, 10)
          ..lineTo(8, 7)
          ..cubicTo(8, 1, 16, 1, 16, 7)
          ..lineTo(16, 10);
        canvas.drawPath(p, paint);
        circle(12, 15, 1);
      case KSymbol.eye:
        final p = Path()
          ..moveTo(2, 12)
          ..quadraticBezierTo(12, 2, 22, 12)
          ..quadraticBezierTo(12, 22, 2, 12);
        canvas.drawPath(p, paint);
        circle(12, 12, 3);
      case KSymbol.clock:
        circle(12, 12, 9);
        path(const [Offset(12, 6), Offset(12, 12), Offset(16, 14)]);
      case KSymbol.pin:
        final p = Path()
          ..moveTo(12, 22)
          ..cubicTo(9, 18, 4, 13, 4, 9)
          ..cubicTo(4, -1, 20, -1, 20, 9)
          ..cubicTo(20, 13, 15, 18, 12, 22)
          ..close();
        canvas.drawPath(p, paint);
        circle(12, 9, 2.5);
      case KSymbol.route:
        circle(5, 18, 2.5);
        circle(19, 5, 2.5);
        final p = Path()
          ..moveTo(7, 18)
          ..lineTo(15, 18)
          ..cubicTo(22, 18, 22, 11, 15, 11)
          ..lineTo(9, 11)
          ..cubicTo(3, 11, 3, 5, 9, 5)
          ..lineTo(16, 5);
        canvas.drawPath(p, paint);
      case KSymbol.money:
        final dollar = Path()
          ..moveTo(18, 7)
          ..cubicTo(8, 1, 4, 10, 12, 12)
          ..cubicTo(21, 14, 17, 23, 6, 18);
        canvas.drawPath(dollar, paint);
        line(12, 2, 12, 22);
      case KSymbol.plus:
        line(12, 4, 12, 20);
        line(4, 12, 20, 12);
      case KSymbol.menu:
        line(4, 7, 20, 7);
        line(4, 12, 20, 12);
        line(4, 17, 20, 17);
      case KSymbol.stop:
        box(5, 5, 14, 14, 2);
      case KSymbol.history:
        final p = Path()
          ..moveTo(3, 11)
          ..cubicTo(4, 2, 17, 1, 21, 9)
          ..cubicTo(25, 19, 11, 25, 5, 18);
        canvas.drawPath(p, paint);
        path(const [Offset(3, 5), Offset(3, 11), Offset(9, 11)]);
        path(const [Offset(12, 7), Offset(12, 12), Offset(16, 14)]);
      case KSymbol.logout:
        path(const [
          Offset(10, 4),
          Offset(4, 4),
          Offset(4, 20),
          Offset(10, 20),
        ]);
        line(9, 12, 21, 12);
        path(const [Offset(16, 7), Offset(21, 12), Offset(16, 17)]);
      case KSymbol.gauge:
        final p = Path()
          ..moveTo(3, 18)
          ..cubicTo(-1, 0, 25, 0, 21, 18);
        canvas.drawPath(p, paint);
        line(3, 18, 21, 18);
        line(12, 14, 17, 8);
        circle(12, 14, 1.5);
      case KSymbol.check:
        path(const [Offset(4, 12), Offset(9, 17), Offset(20, 6)]);
      case KSymbol.close:
        line(6, 6, 18, 18);
        line(18, 6, 6, 18);
      case KSymbol.crosshair:
        circle(12, 12, 7);
        circle(12, 12, 2);
        line(12, 2, 12, 5);
        line(12, 19, 12, 22);
        line(2, 12, 5, 12);
        line(19, 12, 22, 12);
      case KSymbol.pause:
        line(9, 5, 9, 19);
        line(15, 5, 15, 19);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SymbolPainter oldDelegate) =>
      oldDelegate.symbol != symbol || oldDelegate.color != color;
}

class KTap extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;
  final String? label;
  const KTap({super.key, required this.onTap, required this.child, this.label});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    enabled: onTap != null,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    ),
  );
}

class KButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final KSymbol? icon;
  final Color color;
  final Color foreground;
  const KButton(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.color = KiloColors.amber,
    this.foreground = KiloColors.ink,
  });
  @override
  Widget build(BuildContext context) => KTap(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: onTap == null ? KiloColors.line : color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            KIcon(icon!, color: foreground, size: 21),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: KText(
              label,
              size: 17,
              color: foreground,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

class KRoundButton extends StatelessWidget {
  final KSymbol icon;
  final String label;
  final VoidCallback? onTap;
  const KRoundButton(this.icon, this.label, {super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => KTap(
    label: label,
    onTap: onTap,
    child: Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: KiloColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: KiloColors.line),
      ),
      child: KIcon(icon, size: 21, color: KiloColors.text),
    ),
  );
}

void paintKiloLogo(Canvas canvas, Rect bounds) {
  canvas.save();
  canvas.translate(bounds.left, bounds.top);
  final size = bounds.size;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * .31),
    ),
    Paint()..color = KiloColors.amber,
  );
  final iconSize = size.width * .625;
  canvas.translate((size.width - iconSize) / 2, (size.height - iconSize) / 2);
  _SymbolPainter(
    KSymbol.taxi,
    KiloColors.ink,
  ).paint(canvas, Size.square(iconSize));
  canvas.restore();
}

class KBrand extends StatelessWidget {
  final bool compact;
  final double? logoSize;
  final double textSize;
  const KBrand({
    super.key,
    this.compact = false,
    this.logoSize,
    this.textSize = 18,
  });
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ClipOval(
        child: Image.asset(
          'assets/branding/brother_kilo.jpg',
          width: logoSize ?? (compact ? 46 : 56),
          height: logoSize ?? (compact ? 46 : 56),
          fit: BoxFit.cover,
        ),
      ),
      const SizedBox(width: 11),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: KText(
            '528 BROTHER KILO',
            size: textSize,
            weight: FontWeight.w800,
            spacing: .8,
          ),
        ),
      ),
    ],
  );
}

class KPage extends StatelessWidget {
  final Widget child;
  final Color color;
  const KPage({
    super.key,
    required this.child,
    this.color = KiloColors.background,
  });
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: color == const Color(0xffffffff)
        ? SystemUiOverlayStyle.dark
        : SystemUiOverlayStyle.light,
    child: ColoredBox(
      color: color,
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(child: child),
      ),
    ),
  );
}

class KRouteArtwork extends StatelessWidget {
  const KRouteArtwork({super.key});
  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _RouteArtworkPainter());
}

class _RouteArtworkPainter extends CustomPainter {
  const _RouteArtworkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xff344552);
    for (var i = 0; i < 8; i++) {
      final dy = i * 12.0;
      final p = Path()
        ..moveTo(-20, size.height * .8 + dy)
        ..cubicTo(
          size.width * .28,
          -35 + dy,
          size.width * .40,
          size.height * .92 + dy,
          size.width * .62,
          size.height * .38 + dy,
        )
        ..cubicTo(
          size.width * .80,
          -12 + dy,
          size.width * .90,
          size.height * .65 + dy,
          size.width + 20,
          dy,
        );
      canvas.drawPath(p, line);
    }
    final accent = Paint()..color = KiloColors.amber;
    final start = Offset(size.width * .19, size.height * .48);
    canvas.drawCircle(start, 5, accent);
    canvas.drawCircle(
      start,
      9,
      Paint()..color = KiloColors.amber.withValues(alpha: .18),
    );
    canvas.drawCircle(Offset(size.width * .80, size.height * .26), 4, accent);
  }

  @override
  bool shouldRepaint(covariant _RouteArtworkPainter oldDelegate) => false;
}
