import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../data/models.dart';
import '../design/kilo_ui.dart';
import '../design/driver_map.dart';
import '../design/navigation.dart';
import '../design/trace_map.dart';
import '../design/extra_icon.dart';
import '../meter/meter_controller.dart';
import '../services/receipt_image.dart';
import 'tools_page.dart';

String money(int amount) => NumberFormat.decimalPattern('en_US').format(amount);
String _clockMinute(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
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

class _MeterPageState extends State<MeterPage> with WidgetsBindingObserver {
  bool busy = false;
  bool _mapOnScreen = true;
  String error = '';
  MeterController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(c.showMapLocation());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(c.hideMapLocation());
    } else if (state == AppLifecycleState.resumed && _mapOnScreen) {
      unawaited(c.showMapLocation(requestPermission: false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(c.hideMapLocation());
    super.dispose();
  }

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
        _mapOnScreen = false;
        await c.hideMapLocation();
        if (!mounted) return;
        try {
          await Navigator.of(context).push(
            kiloRoute(
              TripSummaryPage(trip: trip, controller: c, completed: true),
            ),
          );
        } finally {
          if (mounted) {
            _mapOnScreen = true;
            unawaited(c.showMapLocation(requestPermission: false));
          }
        }
      }
    });
  }

  Future<void> cancel() async {
    final legacy = c.active?.fare.area == null;
    if (!await confirm(
          'Cancel this trip?',
          legacy
              ? 'This server cannot record cancellations yet. Cancelling will discard this trip.'
              : 'This trip will be marked as cancelled in your history.',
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
      await c.signOut();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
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
          for (var i = 0; i < presets.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            KTap(
              onTap: () => Navigator.of(sheet).pop(i),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: KiloColors.raised,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: KiloColors.line),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: KiloColors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ExtraIcon(
                        presets[i]['icon'] as String?,
                        color: KiloColors.amber,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: KText(
                        presets[i]['label'] as String,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    KText(
                      '${money(intValue(presets[i]['amount']))} MMK',
                      color: KiloColors.amber,
                      size: 14,
                      weight: FontWeight.w600,
                      numeric: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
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
    _mapOnScreen = false;
    await c.hideMapLocation();
    if (!mounted) return;
    try {
      await Navigator.of(context).push(kiloRoute(HistoryPage(controller: c)));
    } finally {
      if (mounted) {
        _mapOnScreen = true;
        unawaited(c.showMapLocation(requestPermission: false));
      }
    }
  }

  Future<void> tools() async {
    _mapOnScreen = false;
    await c.hideMapLocation();
    if (!mounted) return;
    try {
      await Navigator.of(context).push(
        kiloRoute(
          DriverToolsPage(
            controller: c,
            historyBuilder: (_) => HistoryPage(controller: c),
            onSignOut: () {
              Navigator.of(context).pop();
              exit();
            },
          ),
        ),
      );
    } finally {
      if (mounted) {
        _mapOnScreen = true;
        unawaited(c.showMapLocation(requestPermission: false));
      }
    }
  }

  Future<void> selectFare() async {
    await Navigator.of(context).push(kiloRoute(FarePickerPage(controller: c)));
  }

  Future<void> startWaiting() async {
    await c.refreshFleet(silent: true);
    if (!mounted) return;
    if (c.updateRequired) {
      await showUpdateNotice(context, c);
      return;
    }
    await run(() => c.startWaiting(refresh: false));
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
            for (final rule in fare.timeRules ?? <Json>[])
              (
                '${rule['name']} · ${_clockMinute(intValue(rule['start_minute']))}–${_clockMinute(intValue(rule['end_minute']))}',
                '+${money(intValue(rule['amount']))} MMK',
              ),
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
              if (fare.timeRules != null)
                (
                  'Time charges',
                  '${money(intValue(breakdown['time_mmk']))} MMK',
                ),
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
              ? 'Paused'
              : waiting
              ? 'Waiting'
              : 'Driving';
          final total = trip?.total ?? c.selectedFare.initialTotal;
          final speed =
              c.speedKph?.round().toString() ??
              (trip?.boarded == true && c.running ? '—' : '0');
          final header = Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Row(
              children: [
                const Expanded(child: KBrand(compact: true)),
                KRoundButton(
                  KSymbol.history,
                  'Trip history',
                  onTap: busy ? null : history,
                ),
                const SizedBox(width: 8),
                KRoundButton(
                  KSymbol.menu,
                  'Driver tools',
                  onTap: busy ? null : tools,
                ),
              ],
            ),
          );
          final meter = Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: KiloColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: KiloColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _StatusChip(
                        state,
                        color: trip == null
                            ? KiloColors.green
                            : KiloColors.amber,
                      ),
                      if (trip == null) ...[
                        const SizedBox(width: 8),
                        KTap(
                          label: 'Select fare',
                          onTap: selectFare,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              KText(
                                c.selectedFare.area == 'outside'
                                    ? 'Outside city'
                                    : 'City',
                                size: 12,
                                color: KiloColors.amber,
                                weight: FontWeight.w700,
                              ),
                              const SizedBox(width: 3),
                              const Icon(
                                Icons.expand_more,
                                size: 16,
                                color: KiloColors.amber,
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Spacer(),
                      KTap(
                        onTap: fareDetails,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 5),
                          child: KText(
                            'Fare details',
                            size: 13,
                            color: KiloColors.amber,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const KText(
                        'Total fare',
                        size: 13,
                        color: KiloColors.muted,
                      ),
                      const SizedBox(width: 10),
                      KText(
                        '${money(total)} MMK',
                        size: 24,
                        color: KiloColors.amber,
                        weight: FontWeight.w800,
                        numeric: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(height: 1, color: KiloColors.line),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _PrimaryMetric(
                        'Distance',
                        "${((trip?.distanceMeters ?? 0) / 1000).toStringAsFixed(2)} km",
                      ),
                      _PrimaryMetric('Speed', '$speed km/h'),
                      _PrimaryMetric(
                        'Total time',
                        durationText(trip?.activeMs ?? 0),
                      ),
                    ],
                  ),
                  if (trip != null && trip.waitingMs > 0) ...[
                    const SizedBox(height: 8),
                    KText(
                      'Waiting · ${durationText(trip.waitingMs)}',
                      size: 13,
                      color: KiloColors.muted,
                      numeric: true,
                    ),
                  ],
                ],
              ),
            ),
          );
          final map = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: KDriverMap(controller: c),
          );
          final footer = Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (c.legacyFareServer) ...[
                  const KText(
                    'Server update required for city pricing and trip history. Only the default fare is available.',
                    color: KiloColors.amber,
                    size: 13,
                  ),
                  const SizedBox(height: 8),
                ],
                if (c.pendingTrips.isNotEmpty) ...[
                  KText(
                    'Trip upload pending. Keep the app open until connected.',
                    color: KiloColors.amber,
                    size: 13,
                  ),
                  KButton(
                    'Retry upload',
                    onTap: busy ? null : () => run(() => c.syncPending()),
                  ),
                  const SizedBox(height: 8),
                ],
                if (error.isNotEmpty || c.sessionRejected) ...[
                  KText(
                    error.isNotEmpty
                        ? error
                        : 'Session expired. Finish any active trip, then sign out and sign in again.',
                    color: KiloColors.red,
                    size: 13,
                  ),
                  const SizedBox(height: 8),
                ],
                KButton(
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
                  color: trip == null
                      ? KiloColors.amber
                      : !c.running
                      ? KiloColors.green
                      : waiting
                      ? KiloColors.amber
                      : KiloColors.red,
                  onTap: busy
                      ? null
                      : trip == null
                      ? startWaiting
                      : !c.running
                      ? () => run(c.resume)
                      : waiting
                      ? () => run(c.boardPassenger)
                      : finish,
                ),
                if (trip != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _MeterAction(
                        KSymbol.pause,
                        'Pause',
                        onTap: busy || !c.running ? null : () => run(c.pause),
                      ),
                      const SizedBox(width: 8),
                      _MeterIconAction(
                        KSymbol.plus,
                        'Extras',
                        onTap: busy ? null : extras,
                      ),
                      const SizedBox(width: 8),
                      _MeterAction(
                        KSymbol.close,
                        'Cancel',
                        onTap: busy ? null : cancel,
                        color: KiloColors.red,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
          return LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 720 && constraints.maxHeight >= 440) {
                final panelWidth = (constraints.maxWidth * .36).clamp(
                  310.0,
                  430.0,
                );
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1600),
                    child: Column(
                      children: [
                        header,
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: map),
                              SizedBox(
                                width: panelWidth,
                                child: LayoutBuilder(
                                  builder: (context, panelConstraints) =>
                                      SingleChildScrollView(
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            minHeight:
                                                panelConstraints.maxHeight,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [meter, footer],
                                          ),
                                        ),
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                );
              }
              if (constraints.maxHeight < 500) {
                return SingleChildScrollView(
                  child: Column(
                    children: [
                      header,
                      meter,
                      SizedBox(height: 250, child: map),
                      footer,
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  header,
                  meter,
                  Expanded(child: map),
                  footer,
                ],
              );
            },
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

class _PrimaryMetric extends StatelessWidget {
  final String label, value;
  const _PrimaryMetric(this.label, this.value);
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KText(
          label,
          size: 13,
          color: KiloColors.muted,
          weight: FontWeight.w600,
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: KText(value, size: 26, weight: FontWeight.w800, numeric: true),
        ),
      ],
    ),
  );
}

class _MeterAction extends StatelessWidget {
  final KSymbol icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;
  const _MeterAction(
    this.icon,
    this.label, {
    required this.onTap,
    this.color = KiloColors.text,
  });
  @override
  Widget build(BuildContext context) => Expanded(
    child: KTap(
      onTap: onTap,
      child: Container(
        height: 43,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: KiloColors.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: KiloColors.line),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            KIcon(
              icon,
              size: 17,
              color: onTap == null ? KiloColors.muted : color,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: KText(
                label,
                size: 13,
                color: color,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MeterIconAction extends StatelessWidget {
  final KSymbol icon;
  final String label;
  final VoidCallback? onTap;
  const _MeterIconAction(this.icon, this.label, {required this.onTap});

  @override
  Widget build(BuildContext context) => KTap(
    label: label,
    onTap: onTap,
    child: Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: KiloColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: KiloColors.line),
      ),
      child: KIcon(
        icon,
        size: 22,
        color: onTap == null ? KiloColors.muted : KiloColors.text,
      ),
    ),
  );
}

class HistoryPage extends StatefulWidget {
  final MeterController controller;
  const HistoryPage({super.key, required this.controller});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String refreshMessage = '';
  int selected = 0;
  String query = '';
  DateTimeRange? range;
  MeterController get controller => widget.controller;

  Future<void> selectDates() async {
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: range,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: KiloColors.amber,
            onPrimary: KiloColors.ink,
            secondary: KiloColors.amber,
            surface: KiloColors.surface,
            onSurface: KiloColors.text,
          ),
        ),
        child: child!,
      ),
    );
    if (result != null && mounted) setState(() => range = result);
  }

  @override
  void initState() {
    super.initState();
    unawaited(refresh());
  }

  Future<void> refresh() async {
    final ok = await controller.refreshHistory();
    if (mounted) {
      setState(
        () => refreshMessage = ok
            ? ''
            : 'Could not load history. Check your connection and retry.',
      );
    }
  }

  Future<void> open(BuildContext context, TripRecord trip) async {
    try {
      await controller.loadPoints(trip);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load the route. Check your connection.'),
          ),
        );
      }
      return;
    }
    if (context.mounted) {
      await Navigator.of(
        context,
      ).push(kiloRoute(TripSummaryPage(trip: trip, controller: controller)));
    }
  }

  @override
  Widget build(BuildContext context) => KPage(
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final allTrips = controller.trips.where(controller.ownsTrip).toList();
        final trips = allTrips.where((trip) {
          final day = DateUtils.dateOnly(trip.startedAt.toLocal());
          final matchesStatus =
              selected == 0 ||
              (selected == 1 && trip.status == TripStatus.completed) ||
              (selected == 2 && trip.status == TripStatus.cancelled);
          final matchesDate =
              range == null ||
              (!day.isBefore(range!.start) && !day.isAfter(range!.end));
          final search =
              '${trip.id} ${trip.fare.name} ${trip.total} ${DateFormat('dd MMM yyyy').format(day)}'
                  .toLowerCase();
          return matchesStatus &&
              matchesDate &&
              search.contains(query.trim().toLowerCase());
        }).toList()..sort((a, b) => b.startedAt.compareTo(a.startedAt));
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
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
                Row(
                  children: [
                    const Expanded(
                      child: KText(
                        'Trip history',
                        size: 32,
                        weight: FontWeight.w800,
                      ),
                    ),
                    KRoundButton(
                      KSymbol.history,
                      'Refresh',
                      onTap: controller.refreshingHistory ? null : refresh,
                    ),
                  ],
                ),
                if (controller.refreshingHistory)
                  const LinearProgressIndicator(),
                if (refreshMessage.isNotEmpty)
                  KText(refreshMessage, color: KiloColors.muted),
                const SizedBox(height: 18),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: KTap(
                          onTap: () => setState(() => selected = i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected == i
                                  ? KiloColors.amber
                                  : KiloColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected == i
                                    ? KiloColors.amber
                                    : KiloColors.line,
                              ),
                            ),
                            child: KText(
                              const ['All', 'Completed', 'Cancelled'][i],
                              size: 13,
                              color: selected == i
                                  ? KiloColors.ink
                                  : KiloColors.text,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  style: const TextStyle(color: KiloColors.text),
                  cursorColor: KiloColors.amber,
                  decoration: InputDecoration(
                    hintText: 'Search trips',
                    hintStyle: const TextStyle(color: KiloColors.muted),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: KiloColors.muted,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Select dates',
                      onPressed: selectDates,
                      icon: const Icon(
                        Icons.calendar_month_outlined,
                        color: KiloColors.amber,
                      ),
                    ),
                    filled: true,
                    fillColor: KiloColors.surface,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: const BorderSide(color: KiloColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: const BorderSide(color: KiloColors.amber),
                    ),
                  ),
                  onChanged: (value) => setState(() => query = value),
                ),
                if (range != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => range = null),
                      icon: const Icon(
                        Icons.close,
                        color: KiloColors.amber,
                        size: 16,
                      ),
                      label: KText(
                        '${DateFormat('dd MMM yyyy').format(range!.start)} – ${DateFormat('dd MMM yyyy').format(range!.end)}',
                        color: KiloColors.amber,
                        size: 13,
                      ),
                    ),
                  ),
                KText(
                  '${trips.length} trips · ${money(trips.where((t) => t.status == TripStatus.completed).fold<int>(0, (n, t) => n + t.total))} MMK',
                  color: KiloColors.muted,
                  size: 13,
                ),
                const SizedBox(height: 12),
                if (trips.isEmpty &&
                    refreshMessage.isEmpty &&
                    !controller.refreshingHistory)
                  KText(
                    selected == 0
                        ? 'No trips yet.'
                        : selected == 1
                        ? 'No completed trips yet.'
                        : 'No cancelled trips yet.',
                    color: KiloColors.muted,
                    size: 16,
                  ),
                for (var index = 0; index < trips.length; index++) ...[
                  if (index == 0 ||
                      !DateUtils.isSameDay(
                        trips[index - 1].startedAt.toLocal(),
                        trips[index].startedAt.toLocal(),
                      )) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 10),
                      child: KText(
                        DateFormat(
                          'EEEE, dd MMM yyyy',
                        ).format(trips[index].startedAt.toLocal()),
                        color: KiloColors.muted,
                        size: 14,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                  KTap(
                    onTap: () => open(context, trips[index]),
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
                                  ).format(trips[index].startedAt.toLocal()),
                                  weight: FontWeight.w700,
                                ),
                                const SizedBox(height: 4),
                                KText(
                                  '${(trips[index].distanceMeters / 1000).toStringAsFixed(2)} km · ${trips[index].status == TripStatus.cancelled ? 'Cancelled' : 'Completed'}',
                                  size: 13,
                                  color: KiloColors.muted,
                                ),
                              ],
                            ),
                          ),
                          if (trips[index].status == TripStatus.completed)
                            KText(
                              '${money(trips[index].total)} MMK',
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
  final MeterController controller;
  final bool completed;
  const TripSummaryPage({
    super.key,
    required this.trip,
    required this.controller,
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
      if (intValue(b['time_mmk']) > 0) 'Time charges': intValue(b['time_mmk']),
      if ((b['adjustment_mmk'] as int) > 0)
        (trip.fare.usesWaitingBlocks ? 'Rounding' : 'Rounding or minimum fare'):
            b['adjustment_mmk'] as int,
    };
    return KPage(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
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
                  trip.status == TripStatus.cancelled
                      ? 'Trip cancelled'
                      : completed
                      ? trip.synced
                            ? 'Trip saved'
                            : 'Upload pending'
                      : 'Trip details',
                  size: 32,
                  weight: FontWeight.w800,
                ),
                const SizedBox(height: 6),
                if (completed && !trip.synced)
                  const KText(
                    'Keep the app open until the trip is uploaded.',
                    color: KiloColors.amber,
                  ),
                KText(
                  DateFormat(
                    'dd MMM yyyy · HH:mm',
                  ).format(trip.startedAt.toLocal()),
                  color: KiloColors.muted,
                ),
                const SizedBox(height: 16),
                if (trip.status != TripStatus.cancelled)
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
                      if (trip.status == TripStatus.cancelled)
                        KText(
                          'Duration: ${durationText(trip.activeMs)}',
                          color: KiloColors.muted,
                        ),
                      if (trip.status != TripStatus.cancelled)
                        for (final row in rows.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Expanded(
                                  child: KText(
                                    row.key,
                                    color: KiloColors.muted,
                                  ),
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
                KTraceMap(
                  points: trip.points,
                  tileTemplate: controller.tileTemplate,
                  attribution: controller.tileAttribution,
                  attributionUrl: controller.tileAttributionUrl,
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (trip.status == TripStatus.completed) ...[
                      Expanded(
                        child: KButton(
                          'Share receipt',
                          color: KiloColors.raised,
                          foreground: KiloColors.text,
                          onTap: () async {
                            try {
                              await shareTripReceipt(
                                context,
                                trip,
                                controller.settings,
                              );
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Could not share the receipt. Please try again.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: KButton(
                        'Done',
                        icon: KSymbol.check,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
