import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';
import '../meter/meter_controller.dart';
import 'kilo_ui.dart';

class KDriverMap extends StatefulWidget {
  final MeterController controller;
  const KDriverMap({super.key, required this.controller});

  @override
  State<KDriverMap> createState() => _KDriverMapState();
}

class _KDriverMapState extends State<KDriverMap> {
  final _map = MapController();
  bool _ready = false;
  bool _following = true;
  bool _hasCenteredLocation = false;
  bool _tileError = false;
  int _tileGeneration = 0;
  String? _routeId;
  int _routePointCount = 0;
  final List<List<LatLng>> _segments = [];

  LatLng? get _position {
    final position = widget.controller.currentPosition;
    return position == null
        ? null
        : LatLng(position.latitude, position.longitude);
  }

  double get _locationZoom =>
      (widget.controller.currentPosition?.accuracy ?? 0) > 100 ? 13 : 16;

  List<List<LatLng>> _routeSegments() {
    final trip = widget.controller.active;
    final points = trip?.points ?? const <TripPoint>[];
    if (_routeId != trip?.id || points.length < _routePointCount) {
      _routeId = trip?.id;
      _routePointCount = 0;
      _segments.clear();
    }
    for (var i = _routePointCount; i < points.length; i++) {
      final point = points[i];
      if (_segments.isEmpty || point.breakBefore) _segments.add([]);
      _segments.last.add(LatLng(point.latitude, point.longitude));
    }
    _routePointCount = points.length;
    return _segments;
  }

  @override
  void didUpdateWidget(covariant KDriverMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final position = _position;
    if (position != null && _ready && _following) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_ready || !_following || _position == null) return;
        final target = _position!;
        final center = _map.camera.center;
        if (center.latitude != target.latitude ||
            center.longitude != target.longitude) {
          _map.move(
            target,
            _hasCenteredLocation ? _map.camera.zoom : _locationZoom,
          );
          _hasCenteredLocation = true;
        }
      });
    }
  }

  void _recenter() {
    final position = _position;
    if (position == null) {
      widget.controller.openMapLocationSettings();
      return;
    }
    _following = true;
    _hasCenteredLocation = true;
    if (_ready) _map.move(position, _locationZoom);
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final position = _position;
    final status = controller.mapLocationStatus;
    final segments = _routeSegments();
    final accuracy = controller.currentPosition?.accuracy;
    final statusText = switch (status) {
      MapLocationStatus.locating => 'Finding location',
      MapLocationStatus.ready =>
        accuracy != null && accuracy > 30 ? 'Approximate location' : 'GPS live',
      MapLocationStatus.stale => 'Last known location',
      MapLocationStatus.permissionDenied => 'Location permission needed',
      MapLocationStatus.permissionBlocked => 'Location access blocked',
      MapLocationStatus.servicesOff => 'Location services off',
      MapLocationStatus.unavailable => 'Location unavailable',
    };
    final needsAction =
        status != MapLocationStatus.ready &&
        status != MapLocationStatus.locating &&
        status != MapLocationStatus.stale;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: position ?? const LatLng(16.84, 96.15),
              initialZoom: position == null ? 13 : _locationZoom,
              onMapReady: () {
                _ready = true;
                _hasCenteredLocation = position != null;
                if (!_hasCenteredLocation && _position != null) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted ||
                        !_ready ||
                        !_following ||
                        _position == null) {
                      return;
                    }
                    _map.move(_position!, _locationZoom);
                    _hasCenteredLocation = true;
                  });
                }
              },
              onPositionChanged: (_, hasGesture) {
                if (hasGesture) _following = false;
              },
            ),
            children: [
              TileLayer(
                key: ValueKey(_tileGeneration),
                urlTemplate: controller.tileTemplate,
                tileProvider: NetworkTileProvider(
                  headers: {
                    'User-Agent':
                        'KiloTaxi/1.0 (+https://kilotaxiapi.protechmm.com)',
                  },
                ),
                errorTileCallback: (tile, error, stackTrace) {
                  if (mounted && !_tileError) {
                    setState(() => _tileError = true);
                  }
                },
              ),
              PolylineLayer(
                polylines: [
                  for (final segment in segments)
                    if (segment.length > 1)
                      Polyline(
                        points: segment,
                        color: const Color(0xffe98b20),
                        strokeWidth: 5,
                      ),
                ],
              ),
              if (position != null && accuracy != null)
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: position,
                      radius: accuracy,
                      useRadiusInMeter: true,
                      color: const Color(0x263a9eff),
                      borderColor: const Color(0x663a9eff),
                      borderStrokeWidth: 1,
                    ),
                  ],
                ),
              if (position != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: position,
                      width: 28,
                      height: 28,
                      child: Center(
                        child: Container(
                          width: 21,
                          height: 21,
                          decoration: BoxDecoration(
                            color: status == MapLocationStatus.stale
                                ? KiloColors.muted
                                : const Color(0xff2585ed),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xffffffff),
                              width: 3,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x55000000),
                                blurRadius: 5,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Positioned(
            top: 10,
            left: 10,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: KiloColors.background.withValues(alpha: .94),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: status == MapLocationStatus.ready
                            ? KiloColors.green
                            : KiloColors.amber,
                      ),
                    ),
                    const SizedBox(width: 7),
                    KText(statusText, size: 12, weight: FontWeight.w700),
                  ],
                ),
              ),
            ),
          ),
          if (needsAction)
            Center(
              child: Container(
                margin: const EdgeInsets.all(20),
                constraints: const BoxConstraints(maxWidth: 280),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KiloColors.background.withValues(alpha: .96),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: KTap(
                  onTap: controller.openMapLocationSettings,
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: KText(
                      status == MapLocationStatus.servicesOff ||
                              status == MapLocationStatus.permissionBlocked
                          ? 'Open location settings'
                          : status == MapLocationStatus.permissionDenied
                          ? 'Allow location'
                          : 'Retry location',
                      color: KiloColors.amber,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          if (_tileError)
            Positioned(
              left: 12,
              right: 58,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: KiloColors.background.withValues(alpha: .96),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: KiloColors.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Expanded(
                      child: KText(
                        'Map tiles unavailable. Check connection and retry.',
                        size: 11,
                        weight: FontWeight.w600,
                      ),
                    ),
                    KTap(
                      onTap: () => setState(() {
                        _tileError = false;
                        _tileGeneration++;
                      }),
                      child: const Padding(
                        padding: EdgeInsets.only(left: 8, top: 4, bottom: 4),
                        child: KText(
                          'Retry',
                          size: 12,
                          color: KiloColors.amber,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            right: 10,
            bottom: 12,
            child: KRoundButton(
              KSymbol.crosshair,
              'Center on current location',
              onTap: _recenter,
            ),
          ),
          Positioned(
            left: 3,
            bottom: 3,
            child: KTap(
              onTap: () => launchUrl(
                Uri.parse(controller.tileAttributionUrl),
                mode: LaunchMode.externalApplication,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                color: const Color(0xeaffffff),
                child: KText(
                  controller.tileAttribution,
                  size: 9,
                  color: KiloColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
