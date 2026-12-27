import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../data/models.dart';

class RouteMap extends StatefulWidget {
  final List<TripPoint> points;
  final bool live;
  final bool expanded;
  final Listenable? listenable;
  const RouteMap({
    super.key,
    required this.points,
    this.live = false,
    this.expanded = false,
    this.listenable,
  });

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  final MapController _map = MapController();
  bool _following = true;
  bool _ready = false;
  int _lastCount = 0;
  List<LatLng> get _positions =>
      widget.points.map((p) => LatLng(p.latitude, p.longitude)).toList();

  @override
  void didUpdateWidget(covariant RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.live &&
        _following &&
        _ready &&
        widget.points.length != _lastCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _ready && _following && widget.points.isNotEmpty) {
          _map.move(_positions.last, _map.camera.zoom);
        }
      });
    }
    _lastCount = widget.points.length;
  }

  void _center() {
    if (!_ready || widget.points.isEmpty) return;
    final positions = _positions;
    _following = true;
    if (!widget.live && positions.length > 1) {
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: positions,
          padding: const EdgeInsets.all(40),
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
    if (positions.isEmpty) {
      return Container(
        height: widget.expanded ? null : 180,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_searching, size: 30),
            SizedBox(height: 8),
            Text('Route unavailable until GPS is recorded'),
          ],
        ),
      );
    }
    final segments = <List<LatLng>>[];
    for (var i = 0; i < positions.length; i++) {
      if (i == 0 || widget.points[i].breakBefore) segments.add([]);
      segments.last.add(positions[i]);
    }
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: widget.expanded ? null : 240,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: positions.last,
                initialZoom: 15,
                initialCameraFit: !widget.live && positions.length > 1
                    ? CameraFit.coordinates(
                        coordinates: positions,
                        padding: const EdgeInsets.all(40),
                      )
                    : null,
                onMapReady: () {
                  _ready = true;
                  _lastCount = widget.points.length;
                },
                onPositionChanged: (camera, gesture) {
                  if (gesture) _following = false;
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
                        Polyline(points: segment, strokeWidth: 5, color: color),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: positions.first,
                      width: 32,
                      height: 32,
                      child: const Icon(
                        Icons.trip_origin,
                        color: Colors.green,
                        size: 28,
                      ),
                    ),
                    Marker(
                      point: positions.last,
                      width: 36,
                      height: 36,
                      child: Icon(
                        widget.live ? Icons.local_taxi : Icons.location_on,
                        color: Colors.deepOrange,
                        size: 32,
                      ),
                    ),
                  ],
                ),
                RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
            Positioned(
              right: 8,
              top: 8,
              child: Column(
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Recenter',
                    onPressed: _center,
                    icon: const Icon(Icons.my_location),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Zoom in',
                    onPressed: () {
                      if (_ready) {
                        _map.move(_map.camera.center, _map.camera.zoom + 1);
                      }
                    },
                    icon: const Icon(Icons.add),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Zoom out',
                    onPressed: () {
                      if (_ready) {
                        _map.move(_map.camera.center, _map.camera.zoom - 1);
                      }
                    },
                    icon: const Icon(Icons.remove),
                  ),
                  if (!widget.expanded)
                    IconButton.filledTonal(
                      tooltip: 'Expand map',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => Scaffold(
                              appBar: AppBar(title: const Text('Route map')),
                              body: SafeArea(
                                child: widget.listenable == null
                                    ? RouteMap(
                                        points: widget.points,
                                        live: widget.live,
                                        expanded: true,
                                      )
                                    : AnimatedBuilder(
                                        animation: widget.listenable!,
                                        builder: (_, __) => RouteMap(
                                          points: widget.points,
                                          live: widget.live,
                                          expanded: true,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.open_in_full),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
