import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import '../data/models.dart';
import '../design/kilo_ui.dart';
import '../design/navigation.dart';
import '../design/trace_map.dart';
import '../meter/meter_controller.dart';

String money(int amount) => NumberFormat.decimalPattern('en_US').format(amount);
String durationText(int milliseconds) {
  final seconds = milliseconds ~/ 1000;
  final minutes = seconds ~/ 60;
  return '${minutes.toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
}

Future<T?> kiloSheet<T>(
  BuildContext context,
  Widget Function(BuildContext) content,
) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Close dialog',
  barrierColor: const Color(0xaa000000),
  transitionDuration: const Duration(milliseconds: 180),
  pageBuilder: (context, _, _) => SafeArea(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * .84,
        ),
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: KiloColors.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: KiloColors.line),
          ),
          child: SingleChildScrollView(child: content(context)),
        ),
      ),
    ),
  ),
  transitionBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
);

class SheetHeading extends StatelessWidget {
  final String title;
  const SheetHeading(this.title, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: KText(title, size: 24, weight: FontWeight.w800)),
      KRoundButton(
        KSymbol.close,
        'Close',
        onTap: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

class MeterPage extends StatefulWidget {
  final MeterController controller;
  const MeterPage({super.key, required this.controller});
  @override
  State<MeterPage> createState() => _MeterPageState();
}

class _MeterPageState extends State<MeterPage> {
  bool busy = false;
  String error = '';
  MeterController get c => widget.controller;

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await action();
    } catch (failure) {
      if (mounted) setState(() => error = friendlyError(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(
    String title,
    String description,
    String action,
    Color color,
  ) async {
    final result = await kiloSheet<bool>(
      context,
      (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeading(title),
          const SizedBox(height: 12),
          KText(description, color: KiloColors.muted, size: 16),
          const SizedBox(height: 22),
          KButton(
            action,
            color: color,
            onTap: () => Navigator.of(sheet).pop(true),
          ),
          const SizedBox(height: 10),
          KButton(
            'Go back',
            color: KiloColors.raised,
            foreground: KiloColors.text,
            onTap: () => Navigator.of(sheet).pop(false),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> finish() async {
    if (!await confirm(
          'Finish this trip?',
          'The fare and recorded route will be saved.',
          'Finish trip',
          KiloColors.red,
        ) ||
        !mounted) {
      return;
    }
    await run(() async {
      final trip = await c.finish();
      if (mounted) {
        await Navigator.of(
          context,
        ).push(kiloRoute(TripSummaryPage(trip: trip, completed: true)));
      }
    });
  }

  Future<void> cancel() async {
    if (!await confirm(
          'Cancel this trip?',
          'The current trip and its recorded route will be discarded.',
          'Cancel trip',
          KiloColors.red,
        ) ||
        !mounted) {
      return;
    }
    await run(c.cancel);
  }

  Future<void> exit() async {
    if (c.active != null) {
      setState(
        () => error = 'Finish or cancel the current trip before signing out.',
      );
      return;
    }
    await run(() async {
      if (!c.preview) await c.signOut();
      if (!mounted) return;
      if (c.preview) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
  }

  Future<void> extras() async {
    final presets = (c.settings['extra_charges'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final trip = c.active;
    final selected = await kiloSheet<int>(
      context,
      (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHeading('Extra charges'),
          const SizedBox(height: 10),
          const KText(
            'Choose an amount set by your admin.',
            color: KiloColors.muted,
          ),
          const SizedBox(height: 18),
          if (presets.isEmpty)
            const KText(
              'No extra charges have been configured.',
              color: KiloColors.muted,
            ),
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < presets.length; i++)
                  SizedBox(
                    width: (constraints.maxWidth - 10) / 2,
                    child: KTap(
                      onTap: () => Navigator.of(sheet).pop(i),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 96),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: KiloColors.raised,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: KiloColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const KIcon(
                              KSymbol.plus,
                              color: KiloColors.amber,
                              size: 19,
                            ),
                            const SizedBox(height: 7),
                            KText(
                              presets[i]['label'] as String,
                              weight: FontWeight.w700,
                            ),
                            const SizedBox(height: 3),
                            KText(
                              '${money(intValue(presets[i]['amount']))} MMK',
                              color: KiloColors.amber,
                              size: 13,
                              weight: FontWeight.w600,
                              numeric: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (trip != null && trip.extras.isNotEmpty) ...[
            const SizedBox(height: 10),
            const KText(
              'Added to this trip',
              color: KiloColors.muted,
              size: 13,
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < trip.extras.length; i++)
              KTap(
                label: 'Remove extra charge',
                onTap: () => Navigator.of(sheet).pop(-2 - i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(child: KText(trip.extras[i]['label'] as String)),
                      const KIcon(
                        KSymbol.close,
                        size: 18,
                        color: KiloColors.red,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
    if (selected == null || !mounted) return;
    if (selected < -1) {
      await run(() => c.removeCharge(-selected - 2));
    } else if (selected >= 0 && selected < presets.length) {
      await run(
        () => c.addCharge(
          presets[selected]['label'] as String,
          intValue(presets[selected]['amount']),
        ),
      );
    }
  }

  Future<void> history() async {
    await Navigator.of(context).push(kiloRoute(HistoryPage(controller: c)));
  }

  Future<void> fareDetails() async {
    await kiloSheet<void>(
      context,
      (sheet) => AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final trip = c.active;
          final fare = trip?.fare ?? c.selectedFare;
          final breakdown = trip?.breakdown;
          final rows = <(String, String)>[
            ('Base fare', '${money(fare.baseFare)} MMK'),
            (
              'Included distance',
              '${(fare.includedMeters / 1000).toStringAsFixed(2)} km',
            ),
            ('Additional distance', '${money(fare.perKm)} MMK / km'),
            (
              'Pickup waiting',
              fare.usesWaitingBlocks
                  ? '${money(fare.waitingBlockAmount!)} MMK / ${fare.waitingBlockMinutes} min completed'
                  : '${money(fare.perWaitMinute)} MMK / min',
            ),
            ('Round up to', '${money(fare.rounding)} MMK'),
            if (breakdown != null) ...[
              (
                'Distance charge',
                '${money(intValue(breakdown['distance_mmk']))} MMK',
              ),
              (
                'Waiting charge',
                '${money(intValue(breakdown['waiting_mmk']))} MMK',
              ),
              ('Extras', '${money(intValue(breakdown['extras_mmk']))} MMK'),
              (
                'Fare adjustment',
                '${money(intValue(breakdown['adjustment_mmk']))} MMK',
              ),
              ('Current total', '${money(trip!.total)} MMK'),
            ],
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHeading('Fare details'),
              const SizedBox(height: 14),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: KText(row.$1, color: KiloColors.muted)),
                      KText(row.$2, weight: FontWeight.w700, numeric: true),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              KButton('Close', onTap: () => Navigator.of(sheet).pop()),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: KPage(
      child: AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final trip = c.active;
          final waiting = trip != null && !trip.boarded;
          final state = trip == null
              ? 'Ready'
              : !c.running
              ? 'Trip paused'
              : waiting
              ? 'Waiting'
              : 'Driving';
          final total = trip?.total ?? c.selectedFare.initialTotal;
          final fare = trip?.fare ?? c.selectedFare;
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(child: KBrand(compact: true)),
                              KRoundButton(
                                KSymbol.history,
                                'Trip history',
                                onTap: history,
                              ),
                              const SizedBox(width: 8),
                              KRoundButton(
                                KSymbol.logout,
                                c.preview ? 'Exit preview' : 'Sign out',
                                onTap: busy ? null : exit,
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: KText(
                                  c.settings['driver_name'] as String? ??
                                      'Driver',
                                  color: KiloColors.muted,
                                  size: 15,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              if (c.preview)
                                const KText(
                                  'DESIGN PREVIEW',
                                  size: 10,
                                  color: KiloColors.amber,
                                  weight: FontWeight.w800,
                                  spacing: 1,
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: KiloColors.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: KiloColors.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Expanded(
                                      child: KText(
                                        'TOTAL FARE',
                                        color: KiloColors.muted,
                                        size: 12,
                                        weight: FontWeight.w700,
                                        spacing: 1.6,
                                      ),
                                    ),
                                    _StatusChip(
                                      state,
                                      color: trip == null
                                          ? KiloColors.green
                                          : KiloColors.amber,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: KText(
                                    money(total),
                                    size: 55,
                                    color: KiloColors.amber,
                                    weight: FontWeight.w800,
                                    spacing: -2,
                                    numeric: true,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const KText(
                                  'MMK',
                                  size: 14,
                                  color: KiloColors.muted,
                                  weight: FontWeight.w700,
                                  spacing: 1.3,
                                ),
                                const SizedBox(height: 16),
                                Container(height: 1, color: KiloColors.line),
                                const SizedBox(height: 12),
                                KText(
                                  'Base ${money(fare.baseFare)} MMK${fare.includedMeters > 0 ? '  ·  ${(fare.includedMeters / 1000).toStringAsFixed(1)} km included' : ''}',
                                  size: 13,
                                  color: KiloColors.muted,
                                ),
                                const SizedBox(height: 4),
                                KText(
                                  '${money(fare.perKm)} MMK / km  ·  ${fare.usesWaitingBlocks ? '${money(fare.waitingBlockAmount!)} MMK / ${fare.waitingBlockMinutes} min waiting' : '${money(fare.perWaitMinute)} MMK / waiting min'}',
                                  size: 13,
                                  color: KiloColors.muted,
                                ),
                                KTap(
                                  onTap: fareDetails,
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8),
                                    child: KText(
                                      'Fare details',
                                      color: KiloColors.amber,
                                      weight: FontWeight.w700,
                                      size: 14,
                                    ),
                                  ),
                                ),
                                if (trip == null && !c.preview)
                                  KText(
                                    c.rateStatus,
                                    size: 12,
                                    color: KiloColors.muted,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _Metric(
                                  'Distance',
                                  ((trip?.distanceMeters ?? 0) / 1000)
                                      .toStringAsFixed(2),
                                  'km',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _Metric(
                                  'Waiting',
                                  durationText(trip?.waitingMs ?? 0),
                                  'min',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _Metric(
                                  'Speed',
                                  c.speedKph?.round().toString() ??
                                      (trip?.boarded == true ? '—' : '0'),
                                  'km/h',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              const KIcon(
                                KSymbol.route,
                                size: 19,
                                color: KiloColors.amber,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: KText(
                                  'Trip route',
                                  size: 18,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              KText(
                                trip == null
                                    ? 'Idle'
                                    : waiting
                                    ? 'Pickup'
                                    : c.gpsStatus.split(' · ').first,
                                size: 12,
                                color: KiloColors.muted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          KTraceMap(
                            points: trip?.points ?? const [],
                            live: true,
                          ),
                          if (trip != null && trip.extras.isNotEmpty) ...[
                            const SizedBox(height: 15),
                            KText(
                              'Extra charges · ${money(intValue(trip.breakdown['extras_mmk']))} MMK',
                              color: KiloColors.muted,
                              size: 14,
                            ),
                          ],
                          if (trip != null) ...[
                            const SizedBox(height: 8),
                            KTap(
                              onTap: busy ? null : cancel,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: KText(
                                  'Cancel trip',
                                  color: KiloColors.red,
                                  size: 14,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: const BoxDecoration(
                  color: KiloColors.background,
                  border: Border(top: BorderSide(color: KiloColors.line)),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (error.isNotEmpty || c.sessionRejected) ...[
                          KText(
                            error.isNotEmpty
                                ? error
                                : 'Session expired. Finish any active trip, then sign out and sign in again.',
                            color: KiloColors.red,
                            size: 14,
                          ),
                          const SizedBox(height: 10),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: KButton(
                                busy
                                    ? 'Please wait…'
                                    : trip == null
                                    ? 'Start waiting'
                                    : !c.running
                                    ? 'Resume trip'
                                    : waiting
                                    ? 'Get in'
                                    : 'Finish trip',
                                icon: trip == null
                                    ? KSymbol.clock
                                    : !c.running
                                    ? KSymbol.arrow
                                    : waiting
                                    ? KSymbol.taxi
                                    : KSymbol.stop,
                                color: trip != null && c.running && !waiting
                                    ? KiloColors.red
                                    : KiloColors.amber,
                                onTap: busy
                                    ? null
                                    : trip == null
                                    ? () => run(c.startWaiting)
                                    : !c.running
                                    ? () => run(c.resume)
                                    : waiting
                                    ? () => run(c.boardPassenger)
                                    : finish,
                              ),
                            ),
                            if (trip != null) ...[
                              const SizedBox(width: 9),
                              KTap(
                                label: 'Extra charges',
                                onTap: busy ? null : extras,
                                child: Container(
                                  height: 56,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: KiloColors.raised,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: KiloColors.line),
                                  ),
                                  child: const Row(
                                    children: [
                                      KIcon(
                                        KSymbol.plus,
                                        color: KiloColors.amber,
                                        size: 19,
                                      ),
                                      SizedBox(width: 5),
                                      KText('Extras', weight: FontWeight.w700),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _StatusChip extends StatelessWidget {
  final String text;
  final Color color;
  const _StatusChip(this.text, {required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        KText(text, color: color, size: 12, weight: FontWeight.w700),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  final String label, value, unit;
  const _Metric(this.label, this.value, this.unit);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: KiloColors.surface,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: KiloColors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KText(
          label,
          color: KiloColors.muted,
          size: 12,
          weight: FontWeight.w600,
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: KText(value, size: 23, weight: FontWeight.w800, numeric: true),
        ),
        KText(unit, color: KiloColors.muted, size: 11),
      ],
    ),
  );
}

class HistoryPage extends StatelessWidget {
  final MeterController controller;
  const HistoryPage({super.key, required this.controller});
  Future<void> open(BuildContext context, TripRecord trip) async {
    await controller.loadPoints(trip);
    if (context.mounted) {
      await Navigator.of(context).push(kiloRoute(TripSummaryPage(trip: trip)));
    }
  }

  @override
  Widget build(BuildContext context) => KPage(
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final id = intValue(controller.settings['paired_driver_id']);
        final trips = controller.trips
            .where((t) => t.fleetDriverId == id)
            .toList();
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: KRoundButton(
                    KSymbol.back,
                    'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(height: 24),
                const KText('Trip history', size: 32, weight: FontWeight.w800),
                const SizedBox(height: 18),
                if (trips.isEmpty)
                  const KText(
                    'Completed trips will appear here.',
                    color: KiloColors.muted,
                    size: 16,
                  ),
                for (final trip in trips) ...[
                  KTap(
                    onTap: () => open(context, trip),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: KiloColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: KiloColors.line),
                      ),
                      child: Row(
                        children: [
                          const KIcon(KSymbol.route, color: KiloColors.amber),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                KText(
                                  DateFormat(
                                    'dd MMM yyyy · HH:mm',
                                  ).format(trip.startedAt.toLocal()),
                                  weight: FontWeight.w700,
                                ),
                                const SizedBox(height: 4),
                                KText(
                                  '${(trip.distanceMeters / 1000).toStringAsFixed(2)} km',
                                  size: 13,
                                  color: KiloColors.muted,
                                ),
                              ],
                            ),
                          ),
                          KText(
                            '${money(trip.total)} MMK',
                            color: KiloColors.amber,
                            weight: FontWeight.w700,
                            size: 14,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

class TripSummaryPage extends StatelessWidget {
  final TripRecord trip;
  final bool completed;
  const TripSummaryPage({
    super.key,
    required this.trip,
    this.completed = false,
  });
  @override
  Widget build(BuildContext context) {
    final b = trip.breakdown;
    final rows = <String, int>{
      'Base fare': b['base_mmk'] as int,
      'Distance': b['distance_mmk'] as int,
      'Waiting': b['waiting_mmk'] as int,
      'Extras': b['extras_mmk'] as int,
      'Fare adjustment': b['adjustment_mmk'] as int,
    };
    return KPage(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KRoundButton(
                  KSymbol.back,
                  'Back',
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(height: 22),
                KText(
                  completed ? 'Trip saved' : 'Trip details',
                  size: 32,
                  weight: FontWeight.w800,
                ),
                const SizedBox(height: 6),
                KText(
                  DateFormat(
                    'dd MMM yyyy · HH:mm',
                  ).format(trip.startedAt.toLocal()),
                  color: KiloColors.muted,
                ),
                const SizedBox(height: 16),
                KText(
                  '${money(trip.total)} MMK',
                  size: 34,
                  color: KiloColors.amber,
                  weight: FontWeight.w800,
                  numeric: true,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: KiloColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: KiloColors.line),
                  ),
                  child: Column(
                    children: [
                      for (final row in rows.entries)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Expanded(
                                child: KText(row.key, color: KiloColors.muted),
                              ),
                              KText(
                                '${money(row.value)} MMK',
                                weight: FontWeight.w700,
                                numeric: true,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const KText(
                  'Recorded route',
                  size: 18,
                  weight: FontWeight.w700,
                ),
                const SizedBox(height: 9),
                KTraceMap(points: trip.points),
                const SizedBox(height: 18),
                if (completed)
                  KButton(
                    'Done',
                    icon: KSymbol.check,
                    onTap: () => Navigator.of(context).pop(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
