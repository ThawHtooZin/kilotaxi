import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/models.dart';
import 'kilo_ui.dart';

class KTraceMap extends StatefulWidget {
  final List<TripPoint> points;
  final bool live;
  final double height;
  final String tileTemplate;
  final String attribution;
  final String attributionUrl;
  const KTraceMap({
    super.key,
    required this.points,
    this.live = false,
    this.height = 184,
    this.tileTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    this.attribution = '© OpenStreetMap contributors',
    this.attributionUrl = 'https://www.openstreetmap.org/copyright',
  });

  @override
  State<KTraceMap> createState() => _KTraceMapState();
}

class _KTraceMapState extends State<KTraceMap> {
  final MapController _map = MapController();
  bool _ready = false;
  bool _follow = true;
  int _count = 0;
  List<LatLng> get _positions =>
      widget.points.map((p) => LatLng(p.latitude, p.longitude)).toList();

  @override
  void didUpdateWidget(covariant KTraceMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.live &&
        _ready &&
        _follow &&
        widget.points.length != _count &&
        widget.points.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _ready && _follow && widget.points.isNotEmpty) {
          _map.move(_positions.last, _map.camera.zoom);
        }
      });
    }
    _count = widget.points.length;
    if (widget.points.isEmpty) _ready = false;
  }

  void _recenter() {
    if (!_ready || widget.points.isEmpty) return;
    _follow = true;
    final positions = _positions;
    if (!widget.live && positions.length > 1) {
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: positions,
          padding: const EdgeInsets.all(28),
        ),
      );
    } else {
      _map.move(positions.last, 15);
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final positions = _positions;
    final segments = <List<LatLng>>[];
    for (var i = 0; i < positions.length; i++) {
      if (i == 0 || widget.points[i].breakBefore) segments.add([]);
      segments.last.add(positions[i]);
    }
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: KiloColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: KiloColors.line),
          ),
          child: positions.isEmpty
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    const KRouteArtwork(),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: KiloColors.background.withValues(alpha: .92),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const KIcon(
                              KSymbol.route,
                              color: KiloColors.amber,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            KText(
                              widget.live
                                  ? 'Route appears after pickup'
                                  : 'No GPS route recorded',
                              color: KiloColors.muted,
                              size: 13,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : Stack(
                  children: [
                    FlutterMap(
                      mapController: _map,
                      options: MapOptions(
                        initialCenter: positions.last,
                        initialZoom: 15,
                        initialCameraFit: positions.length > 1
                            ? CameraFit.coordinates(
                                coordinates: positions,
                                padding: const EdgeInsets.all(28),
                              )
                            : null,
                        onMapReady: () {
                          _ready = true;
                          _count = widget.points.length;
                        },
                        onPositionChanged: (_, gesture) {
                          if (gesture) _follow = false;
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: widget.tileTemplate,
                          tileProvider: NetworkTileProvider(
                            headers: {
                              'User-Agent':
                                  'KiloTaxi/1.0 (+https://kilotaxiapi.protechmm.com)',
                            },
                          ),
                        ),
                        PolylineLayer(
                          polylines: [
                            for (final segment in segments)
                              if (segment.length > 1)
                                Polyline(
                                  points: segment,
                                  color: const Color(0xffd37a15),
                                  strokeWidth: 5,
                                ),
                          ],
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: positions.first,
                              width: 16,
                              height: 16,
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                  color: KiloColors.green,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            Marker(
                              point: positions.last,
                              width: 22,
                              height: 22,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: KiloColors.amber,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: KiloColors.ink,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: KRoundButton(
                        KSymbol.crosshair,
                        'Center route',
                        onTap: _recenter,
                      ),
                    ),
                    Positioned(
                      left: 4,
                      bottom: 4,
                      child: KTap(
                        onTap: () => launchUrl(
                          Uri.parse(widget.attributionUrl),
                          mode: LaunchMode.externalApplication,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 3,
                          ),
                          color: const Color(0xeaffffff),
                          child: KText(
                            widget.attribution,
                            size: 9,
                            color: KiloColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
