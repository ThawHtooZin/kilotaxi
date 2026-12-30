import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:uuid/uuid.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../data/local_store.dart';
import '../data/models.dart';
import '../services/fleet_service.dart';
import '../services/active_trip_service.dart';
import 'gps_quality.dart';

enum MapLocationStatus {
  locating,
  ready,
  stale,
  permissionDenied,
  permissionBlocked,
  servicesOff,
  unavailable,
}

class MeterController extends ChangeNotifier {
  static const productionApiBase = 'https://kilotaxiapi.protechmm.com/api/v1';
  final LocalStore store;
  final FleetService fleet;
  MeterController(this.store, this.fleet);

  Json settings = {};
  Uint8List? driverPhoto;
  List<TripRecord> trips = [];
  TripRecord? active;
  bool running = false;
  bool syncing = false;
  final List<TripRecord> pendingTrips = [];
  Timer? _retryUploads;
  bool refreshingHistory = false;
  bool sessionRejected = false;
  String gpsStatus = 'Waiting for GPS';
  String syncStatus = '';
  String rateStatus = 'Checking rates';
  bool get legacyFareServer => settings['fare_model'] == 'blocks-v1';
  String appVersion = '';
  Json driverTools = {};
  Map? get _mapPolicy => driverTools['policy'] as Map?;
  String get tileTemplate =>
      _mapPolicy?['tile_template'] as String? ??
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  String get tileAttribution => _mapPolicy?['tile_template'] == null
      ? '© OpenStreetMap contributors'
      : _mapPolicy?['tile_attribution'] as String? ?? 'Map attribution';
  String get tileAttributionUrl => _mapPolicy?['tile_template'] == null
      ? 'https://www.openstreetmap.org/copyright'
      : _mapPolicy?['tile_attribution_url'] as String? ?? '';
  double? speedKph;
  Position? currentPosition;
  MapLocationStatus mapLocationStatus = MapLocationStatus.locating;
  DateTime? _lastTick;
  DateTime? _lastFixAt;
  Position? _lastPosition;
  Position? _movementAnchor;
  TripPoint? _lastPoint;
  bool _breakNext = false;
  StreamSubscription<Position>? _location;
  StreamSubscription<Position>? _mapLocation;
  bool _mapVisible = false;
  bool _mapStarting = false;
  int _mapGeneration = 0;
  ActiveTripService? _tracking;
  String? trackingWarning;
  Timer? _timer;
  Timer? _mapFreshnessTimer;
  Future<void> _queue = Future.value();

  static Json get defaults => {
    'driver_name': '',
    'phone': '',
    'vehicle_model': '',
    'registration': '',
    'group_name': '',
    'receipt_header': 'Kilo Taxi',
    'receipt_footer': 'Thank you',
    'language': 'my',
    'dark': false,
    'wake_lock': true,
    'sound': true,
    'hotline': null,
    'extra_charges': [],
    'fares': [const FareConfig().toJson()],
    'selected_fare_id': 0,
    'api_url': const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: productionApiBase,
    ),
    'paired_driver_id': null,
    'phone_login_session': false,
    'printer_device': '',
    'printer_service': '',
    'printer_characteristic': '',
  };

  List<FareConfig> get fares => (settings['fares'] as List)
      .map(
        (item) => FareConfig.fromJson(Map<String, dynamic>.from(item as Map)),
      )
      .toList();

  FareConfig get selectedFare => fares.firstWhere(
    (fare) => fare.id == intValue(settings['selected_fare_id']),
    orElse: () => fares.first,
  );

  bool ownsTrip(TripRecord trip) =>
      trip.fleetDriverId == settings['paired_driver_id'] &&
      trip.fleetDriverId != null &&
      trip.fleetAddress ==
          (settings['api_url'] as String).replaceFirst(RegExp(r'/+$'), '');

  Future<void> initialize() async {
    await store.open();
    try {
      appVersion = (await PackageInfo.fromPlatform()).version;
    } catch (_) {}
    settings = {...defaults, ...?await store.read('settings')};
    await store.remove('driver_tools');
    const configuredApi = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: productionApiBase,
    );
    if (configuredApi.isNotEmpty && settings['api_url'] != configuredApi) {
      await fleet.clearToken();
      settings = {
        ...settings,
        'api_url': configuredApi,
        'phone_login_session': false,
        'paired_driver_id': null,
        'fare_authorization': null,
        'hotline': null,
      };
      await store.write('settings', settings);
    }
    if (settings['phone_login_session'] != true) {
      try {
        await fleet.clearToken();
      } catch (_) {}
    }
    final legacy = await store.recoverLegacyTrips();
    active = legacy.active;
    final saved = await store.read('active_trip_v5');
    if (active == null && saved?['trip'] is Map) {
      active = TripRecord.fromJson(
        Map<String, dynamic>.from(saved!['trip'] as Map),
      );
      final savedAt = DateTime.tryParse(saved['saved_at'] as String? ?? '');
      if (saved['running'] == true && active!.boarded && savedAt != null) {
        try {
          await _permission();
          final now = DateTime.now().toUtc();
          final elapsed = math.max(0, now.difference(savedAt).inMilliseconds);
          active!.activeMs += elapsed;
          if (active!.isWaiting) active!.waitingMs += elapsed;
          await _startTracking();
          final samples = await _tracking?.recoverSamples(savedAt) ?? [];
          if (!active!.isWaiting) _recoverDistance(samples, savedAt);
          _activate();
          await _saveActive();
        } catch (_) {
          gpsStatus = 'Trip recovered. Resume when location is available.';
        }
      } else {
        gpsStatus = 'Trip recovered. Resume when ready.';
      }
    }
    pendingTrips.addAll(legacy.pending);
    if (pendingTrips.isNotEmpty) _scheduleUploads();
    notifyListeners();
    unawaited(refreshFleet(silent: true));
  }

  void _recoverDistance(List<Json> samples, DateTime after) {
    final trip = active!;
    TripPoint? previous = trip.points.isEmpty ? null : trip.points.last;
    for (final sample in samples) {
      final time = DateTime.tryParse(sample['recorded_at'] as String? ?? '');
      final lat = sample['latitude'] as num?;
      final lng = sample['longitude'] as num?;
      final accuracy = (sample['accuracy_m'] as num?)?.toDouble() ?? 30;
      if (time == null ||
          time.isBefore(after) ||
          lat == null ||
          lng == null ||
          accuracy > maximumGpsAccuracyMeters) {
        continue;
      }
      if (previous != null) {
        final seconds = time.difference(previous.time).inMilliseconds / 1000;
        if (seconds <= 0) continue;
        final distance = Geolocator.distanceBetween(
          previous.latitude,
          previous.longitude,
          lat.toDouble(),
          lng.toDouble(),
        );
        if (seconds <= 60 && distance / seconds * 3.6 > 200) continue;
        if (seconds <= 60 && distance < gpsDistanceThreshold(accuracy)) {
          continue;
        }
        if (seconds <= 60) trip.distanceMeters += distance;
      }
      final point = TripPoint(
        lat.toDouble(),
        lng.toDouble(),
        accuracy,
        time.toUtc(),
        breakBefore:
            previous != null && time.difference(previous.time).inSeconds > 60,
      );
      trip.points.add(point);
      previous = point;
    }
  }

  Future<T> _serial<T>(Future<T> Function() operation) {
    final next = _queue.then((_) => operation());
    _queue = next.then((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> updateSettings(Json values) async {
    settings = {...settings, ...values};
    await store.write('settings', settings);
    if (running) await _wakeLock();
    notifyListeners();
  }

  Future<void> _wakeLock() async {
    try {
      if (running && settings['wake_lock'] == true) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
  }

  void _sound() {
    if (settings['sound'] == true) {
      unawaited(SystemSound.play(SystemSoundType.click));
    }
  }

  Future<void> _permission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception(
        'Location services are off. Turn them on to start a trip.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is required. Enable it in your phone settings.',
      );
    }
  }

  Future<void> showMapLocation({bool requestPermission = true}) async {
    _mapVisible = true;
    if (running &&
        (active?.boarded == true && active?.waitingDuringTrip != true) &&
        {
          MapLocationStatus.unavailable,
          MapLocationStatus.servicesOff,
          MapLocationStatus.permissionDenied,
          MapLocationStatus.permissionBlocked,
        }.contains(mapLocationStatus)) {
      await _restartDrivingLocation(requestPermission: false);
      return;
    }
    await requestMapLocation(requestPermission: requestPermission);
  }

  Future<void> hideMapLocation() async {
    _mapVisible = false;
    await _stopMapLocation();
  }

  Future<void> _stopMapLocation() async {
    _mapGeneration++;
    _mapStarting = false;
    _mapFreshnessTimer?.cancel();
    _mapFreshnessTimer = null;
    final subscription = _mapLocation;
    _mapLocation = null;
    await subscription?.cancel();
  }

  Future<void> requestMapLocation({bool requestPermission = true}) async {
    if (!_mapVisible ||
        _mapStarting ||
        _mapLocation != null ||
        (running &&
            (active?.boarded == true && active?.waitingDuringTrip != true))) {
      return;
    }
    final generation = ++_mapGeneration;
    _mapStarting = true;
    final previous = currentPosition;
    if (previous != null &&
        DateTime.now().toUtc().difference(previous.timestamp.toUtc()) >
            const Duration(seconds: 30)) {
      currentPosition = null;
    }
    mapLocationStatus = MapLocationStatus.locating;
    notifyListeners();
    bool isCurrent() => _mapVisible && generation == _mapGeneration;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (isCurrent()) {
          currentPosition = null;
          mapLocationStatus = MapLocationStatus.servicesOff;
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied &&
          requestPermission &&
          isCurrent()) {
        permission = await Geolocator.requestPermission();
      }
      if (!isCurrent()) return;
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        currentPosition = null;
        mapLocationStatus = permission == LocationPermission.deniedForever
            ? MapLocationStatus.permissionBlocked
            : MapLocationStatus.permissionDenied;
        return;
      }
      if (running &&
          (active?.boarded == true && active?.waitingDuringTrip != true)) {
        return;
      }
      final LocationSettings mapSettings = Platform.isIOS
          ? AppleSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 0,
              activityType: ActivityType.automotiveNavigation,
              pauseLocationUpdatesAutomatically: false,
              allowBackgroundLocationUpdates: false,
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 0,
            );
      _mapLocation = Geolocator.getPositionStream(locationSettings: mapSettings)
          .listen(
            (position) {
              if (isCurrent()) _updateMapPosition(position);
            },
            onError: (Object error) {
              if (!isCurrent()) return;
              mapLocationStatus = MapLocationStatus.unavailable;
              final subscription = _mapLocation;
              _mapLocation = null;
              _mapFreshnessTimer?.cancel();
              _mapFreshnessTimer = null;
              _mapGeneration++;
              unawaited(subscription?.cancel());
              notifyListeners();
            },
          );
      _mapFreshnessTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _expireMapPosition(),
      );
      unawaited(_loadLastMapPosition(generation));
    } catch (_) {
      if (isCurrent()) mapLocationStatus = MapLocationStatus.unavailable;
    } finally {
      if (isCurrent()) {
        _mapStarting = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadLastMapPosition(int generation) async {
    try {
      final position = await Geolocator.getLastKnownPosition();
      if (_mapVisible && generation == _mapGeneration && position != null) {
        _updateMapPosition(position);
      }
    } catch (_) {}
  }

  void _updateMapPosition(Position position) {
    if (!isUsableMapFix(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
          timestamp: position.timestamp,
          now: DateTime.now(),
        ) ||
        (currentPosition != null &&
            position.timestamp.isBefore(currentPosition!.timestamp))) {
      return;
    }
    currentPosition = position;
    mapLocationStatus = MapLocationStatus.ready;
    notifyListeners();
  }

  void _expireMapPosition() {
    final position = currentPosition;
    if (position != null &&
        mapLocationStatus == MapLocationStatus.ready &&
        DateTime.now().toUtc().difference(position.timestamp.toUtc()) >
            const Duration(seconds: 30)) {
      mapLocationStatus = MapLocationStatus.stale;
      notifyListeners();
    }
  }

  Future<void> openMapLocationSettings() async {
    if (mapLocationStatus == MapLocationStatus.servicesOff) {
      await Geolocator.openLocationSettings();
    } else if (mapLocationStatus == MapLocationStatus.permissionBlocked) {
      await Geolocator.openAppSettings();
    } else if (running &&
        (active?.boarded == true && active?.waitingDuringTrip != true)) {
      await _restartDrivingLocation(requestPermission: true);
    } else {
      await requestMapLocation();
    }
  }

  Future<void> _restartDrivingLocation({
    required bool requestPermission,
  }) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        mapLocationStatus = MapLocationStatus.servicesOff;
        currentPosition = null;
        notifyListeners();
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        mapLocationStatus = permission == LocationPermission.deniedForever
            ? MapLocationStatus.permissionBlocked
            : MapLocationStatus.permissionDenied;
        currentPosition = null;
        notifyListeners();
        return;
      }
      await _serial(() async {
        if (!running ||
            (active?.boarded != true || active?.waitingDuringTrip == true)) {
          return;
        }
        _advance(DateTime.now().toUtc());
        await _stopSources();
        mapLocationStatus = MapLocationStatus.locating;
        _activate();
        notifyListeners();
      });
    } catch (_) {
      mapLocationStatus = MapLocationStatus.unavailable;
      notifyListeners();
    }
  }

  Future<void> _drivingLocationError() async {
    var status = MapLocationStatus.unavailable;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        status = MapLocationStatus.servicesOff;
      } else {
        final permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.deniedForever) {
          status = MapLocationStatus.permissionBlocked;
        } else if (permission == LocationPermission.denied) {
          status = MapLocationStatus.permissionDenied;
        }
      }
    } catch (_) {}
    if (running &&
        (active?.boarded == true && active?.waitingDuringTrip != true)) {
      currentPosition = null;
      mapLocationStatus = status;
      notifyListeners();
    }
  }

  Future<void> start() async {
    await _permission();
    await _startTrip(boarded: true);
  }

  Future<void> startWaiting({bool refresh = true}) async {
    if (refresh) await refreshFleet(silent: true);
    if (sessionRejected) {
      throw Exception('Your driver session has expired. Sign in again.');
    }
    if (updateRequired) {
      throw Exception('Update Kilo Taxi before starting a new trip.');
    }
    if (_fareAuthorization == null) {
      throw Exception(
        'Connect to the fleet server to download the fare settings.',
      );
    }
    if (!selectedFare.usesWaitingMinutes) {
      throw Exception('Connect to the fleet server to update fare settings.');
    }
    await _startTrip(boarded: false);
  }

  Future<void> _startTrip({required bool boarded}) async {
    await _serial(() async {
      if (active != null) throw Exception('A trip is already active.');
      if (settings['fare_model'] != 'operations-v5' ||
          _fareAuthorization == null) {
        throw Exception('Connect to the fleet server to update fare settings.');
      }
      active = TripRecord(
        id: const Uuid().v4(),
        startedAt: DateTime.now().toUtc(),
        fare: selectedFare,
        boarded: boarded,
        fareAuthorization: _fareAuthorization,
        fleetDriverId: settings['paired_driver_id'] == null
            ? null
            : intValue(settings['paired_driver_id']),
        fleetAddress: settings['paired_driver_id'] == null
            ? null
            : fleet.normalizeBase(settings['api_url'] as String),
      );
      if (boarded) await _startTracking();
      _activate();
      await _saveActive();
      _sound();
      notifyListeners();
    });
  }

  Future<void> _startTracking() async {
    final trip = active;
    if (trip == null || trip.fare.oneDropMmk == null) return;
    trip.departedAt ??= DateTime.now().toUtc();
    final token = await fleet.token;
    if (token == null) return;
    _tracking = ActiveTripService(settings['api_url'] as String, token, trip);
    await _tracking!.start();
    if (Platform.isAndroid && !_tracking!.nativeTracking) {
      trackingWarning =
          'Background tracking is unavailable. Keep Kilo Taxi open.';
    } else if (Platform.isIOS &&
        await Geolocator.checkPermission() != LocationPermission.always) {
      trackingWarning =
          'Background location may be limited by your iPhone permissions.';
    } else {
      trackingWarning = null;
    }
  }

  Future<void> _saveActive() async {
    final trip = active;
    if (trip == null) return;
    await store.write('active_trip_v5', {
      'trip': trip.toJson(includePoints: true),
      'running': running,
      'saved_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  String? get _fareAuthorization {
    final authorizations = settings['fare_authorizations'];
    if (authorizations is Map) {
      return authorizations[selectedFare.id.toString()] as String?;
    }
    return settings['fare_authorization'] as String?;
  }

  bool get updateRequired {
    final minimum =
        (driverTools['policy'] as Map?)?['minimum_version'] as String?;
    if (minimum == null || appVersion.isEmpty) return false;
    List<int> parts(String value) =>
        value.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final current = parts(appVersion);
    final required = parts(minimum);
    for (var i = 0; i < 3; i++) {
      final a = i < current.length ? current[i] : 0;
      final b = i < required.length ? required[i] : 0;
      if (a != b) return a < b;
    }
    return false;
  }

  Future<void> selectFare(int id) async {
    if (active != null) {
      throw Exception('Finish or cancel the current trip first.');
    }
    if (!fares.any((fare) => fare.id == id)) return;
    await updateSettings({'selected_fare_id': id});
  }

  Future<void> refreshTools() async {
    final credential = await fleet.token;
    if (credential == null) return;
    try {
      final data = await fleet.tools(settings['api_url'] as String, credential);
      if (credential != await fleet.token) return;
      driverTools = data;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> readAnnouncement(int id) async {
    final credential = await fleet.token;
    if (credential == null) throw Exception('Sign in to read announcements.');
    await fleet.readAnnouncement(settings['api_url'] as String, credential, id);
    await refreshTools();
  }

  Future<void> resume() async {
    if (active?.boarded != false) await _permission();
    await _serial(() async {
      if (active == null || running) return;
      if (active!.boarded && _tracking == null) await _startTracking();
      _activate();
      await _saveActive();
      _sound();
      notifyListeners();
    });
  }

  void _activate() {
    running = true;
    _lastTick = DateTime.now().toUtc();
    _lastFixAt = null;
    _lastPosition = null;
    _movementAnchor = null;
    _lastPoint = null;
    _breakNext = active!.points.isNotEmpty;
    speedKph = null;
    if (active!.isWaiting) {
      gpsStatus = active!.boarded
          ? 'Waiting during trip'
          : 'Waiting for passenger';
      unawaited(requestMapLocation(requestPermission: false));
      _startClock();
      unawaited(_wakeLock());
      return;
    }
    unawaited(_stopMapLocation());
    _expireMapPosition();
    gpsStatus = 'Waiting for GPS';
    final LocationSettings locationSettings;
    if (Platform.isAndroid) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 5),
      );
    } else if (Platform.isIOS) {
      locationSettings = AppleSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    } else {
      locationSettings = const LocationSettings(
        accuracy: LocationAccuracy.high,
      );
    }
    _location = Geolocator.getPositionStream(locationSettings: locationSettings)
        .listen(
          (position) {
            unawaited(
              _serial(() async {
                if (!running || active == null || active!.isWaiting) return;
                await _position(position);
              }).catchError((Object error) {
                gpsStatus = 'GPS update unavailable';
                notifyListeners();
              }),
            );
          },
          onError: (Object error) {
            _lastFixAt = null;
            speedKph = null;
            gpsStatus = 'GPS unavailable';
            unawaited(_drivingLocationError());
            notifyListeners();
          },
        );
    _startClock();
    unawaited(_wakeLock());
  }

  void _startClock() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(
        _serial(() async {
          if (!running || active == null) return;
          _advance(DateTime.now().toUtc());
          _expireMapPosition();
          if (!active!.isWaiting &&
              (_lastFixAt == null ||
                  DateTime.now().toUtc().difference(_lastFixAt!).inSeconds >
                      15)) {
            gpsStatus = 'Waiting for GPS';
            speedKph = null;
          }
          await _saveActive();
          notifyListeners();
        }).catchError((Object error) {
          gpsStatus = 'Local storage unavailable';
          notifyListeners();
        }),
      );
    });
  }

  Future<void> boardPassenger() async {
    await _permission();
    await _serial(() async {
      if (active == null || active!.boarded) return;
      _advance(DateTime.now().toUtc());
      _timer?.cancel();
      active!.boarded = true;
      await _startTracking();
      _activate();
      await _saveActive();
      _sound();
      notifyListeners();
    });
  }

  Future<void> waitDuringTrip() => _serial(() async {
    if (active == null ||
        !active!.boarded ||
        active!.waitingDuringTrip ||
        !running) {
      return;
    }
    _advance(DateTime.now().toUtc());
    active!.waitingDuringTrip = true;
    await _stopSources();
    _activate();
    await _saveActive();
    _sound();
    notifyListeners();
  });

  Future<void> continueDriving() async {
    await _permission();
    await _serial(() async {
      if (active == null || !active!.waitingDuringTrip || !running) return;
      _advance(DateTime.now().toUtc());
      await _stopSources();
      active!.waitingDuringTrip = false;
      _activate();
      await _saveActive();
      _sound();
      notifyListeners();
    });
  }

  void _advance(DateTime now) {
    if (!running || active == null || _lastTick == null) return;
    final from = _lastTick!;
    final elapsed = math.max(0, now.difference(from).inMilliseconds);
    active!.activeMs += elapsed;
    if (active!.isWaiting) active!.waitingMs += elapsed;
    _lastTick = now;
  }

  Future<void> _position(Position position) async {
    if (!running || active == null || active!.isWaiting) return;
    final now = DateTime.now().toUtc();
    _advance(now);
    final time = position.timestamp.toUtc();
    if (!isUsableMapFix(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
          timestamp: time,
          now: now,
        ) ||
        position.accuracy > maximumGpsAccuracyMeters ||
        now.difference(time).inSeconds > 20 ||
        time.difference(now).inSeconds > 5) {
      if (currentPosition == null) _updateMapPosition(position);
      gpsStatus = 'Low GPS accuracy';
      notifyListeners();
      return;
    }
    final previous = _lastPosition;
    double? inferredSpeed;
    var displacement = 0.0;
    if (previous != null) {
      final seconds =
          time.difference(previous.timestamp.toUtc()).inMilliseconds / 1000;
      if (seconds <= 0) return;
      displacement = Geolocator.distanceBetween(
        previous.latitude,
        previous.longitude,
        position.latitude,
        position.longitude,
      );
      inferredSpeed = displacement / seconds * 3.6;
      if (seconds > 60) {
        _lastPoint = null;
        _breakNext = true;
      } else if (inferredSpeed > 200 && displacement > 10) {
        gpsStatus = 'GPS jump ignored';
        notifyListeners();
        return;
      }
    }
    _updateMapPosition(position);
    _tracking?.position(
      position.latitude,
      position.longitude,
      position.accuracy,
      time,
    );
    speedKph = position.speed >= 0 ? position.speed * 3.6 : inferredSpeed;
    _lastPosition = position;
    _lastFixAt = now;
    var anchor = _movementAnchor ?? position;
    var anchorSeconds =
        time.difference(anchor.timestamp.toUtc()).inMilliseconds / 1000;
    if (anchorSeconds > 60 || anchorSeconds < 0) {
      anchor = position;
      anchorSeconds = 0;
    }
    _movementAnchor = anchor;
    if (_lastPoint == null) {
      final point = TripPoint(
        position.latitude,
        position.longitude,
        position.accuracy,
        time,
        breakBefore: _breakNext,
      );
      active!.points.add(point);
      _lastPoint = point;
      _breakNext = false;
    }
    final movementDistance = Geolocator.distanceBetween(
      anchor.latitude,
      anchor.longitude,
      position.latitude,
      position.longitude,
    );
    final movementSpeed = anchorSeconds >= 3
        ? movementDistance / anchorSeconds * 3.6
        : null;
    if (!isMovingGpsFix(
      speedKph: position.speed >= 0 ? speedKph : null,
      inferredSpeedKph: movementSpeed,
      displacementMeters: movementDistance,
      accuracyMeters: position.accuracy,
    )) {
      if (position.speed.isFinite &&
          position.speed >= 0 &&
          position.speed * 3.6 < 3) {
        active!.maxSpeedKph ??= 0;
      }
      gpsStatus = 'Waiting for movement';
      notifyListeners();
      return;
    }
    _movementAnchor = position;
    if ((speedKph ?? 0) < 3 && movementSpeed != null) speedKph = movementSpeed;
    final measuredSpeed = speedKph;
    if (measuredSpeed != null &&
        measuredSpeed.isFinite &&
        measuredSpeed >= 0 &&
        measuredSpeed <= 200) {
      active!.maxSpeedKph = math.max(active!.maxSpeedKph ?? 0, measuredSpeed);
    }
    gpsStatus = 'GPS ready · ${position.accuracy.round()} m';
    TripPoint? point;
    final last = _lastPoint;
    final distance = last == null
        ? 0.0
        : Geolocator.distanceBetween(
            last.latitude,
            last.longitude,
            position.latitude,
            position.longitude,
          );
    if (last == null || distance >= gpsDistanceThreshold(position.accuracy)) {
      if (last != null) active!.distanceMeters += distance;
      point = TripPoint(
        position.latitude,
        position.longitude,
        position.accuracy,
        time,
        breakBefore: _breakNext,
      );
      active!.points.add(point);
      _lastPoint = point;
      _breakNext = false;
    }
    notifyListeners();
  }

  Future<void> _stopSources() async {
    _timer?.cancel();
    _timer = null;
    final subscription = _location;
    _location = null;
    await subscription?.cancel();
    _lastTick = null;
    _lastFixAt = null;
    speedKph = null;
    await _wakeLock();
  }

  Future<void> pause() => _serial(() async {
    if (active == null || !running) return;
    _advance(DateTime.now().toUtc());
    running = false;
    await _stopSources();
    gpsStatus = 'Paused';
    await _saveActive();
    unawaited(requestMapLocation(requestPermission: false));
    _sound();
    notifyListeners();
  });

  Future<void> oneDrop() =>
      addCharge('OneDrop', active?.fare.oneDropMmk ?? 500, type: 'one_drop');

  Future<void> addCharge(String label, int amount, {String type = 'extra'}) =>
      _serial(() async {
        if (active == null || amount < 0 || label.trim().isEmpty) return;
        if (active!.extras.length >= 1000) {
          throw Exception('A trip can contain up to 1,000 extra charges.');
        }
        active!.extras.add({'label': label.trim(), 'amount': amount});
        final fix = currentPosition ?? _lastPosition;
        final now = DateTime.now().toUtc();
        final fresh =
            fix != null &&
            fix.accuracy <= maximumGpsAccuracyMeters &&
            now.difference(fix.timestamp.toUtc()).inSeconds.abs() <= 20;
        active!.chargeEvents.add({
          'event_id': const Uuid().v4(),
          'type': type,
          'label': label.trim(),
          'amount_mmk': amount,
          'occurred_at': now.toIso8601String(),
          'latitude': fresh ? fix.latitude : null,
          'longitude': fresh ? fix.longitude : null,
          'accuracy_m': fix?.accuracy,
          'fix_status': fresh ? 'valid' : (fix == null ? 'missing' : 'stale'),
        });
        await _saveActive();
        if (_tracking != null) unawaited(_tracking!.sync());
        notifyListeners();
      });

  Future<void> removeCharge(int index) => _serial(() async {
    final trip = active;
    if (trip == null || index < 0 || index >= trip.extras.length) return;
    trip.extras.removeAt(index);
    if (index < trip.chargeEvents.length) trip.chargeEvents.removeAt(index);
    await _saveActive();
    if (_tracking != null) unawaited(_tracking!.sync());
    notifyListeners();
  });

  void _scheduleUploads() {
    if (_retryUploads != null) return;
    _retryUploads = Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(syncPending(silent: true));
    });
  }

  void _queueFinishedTrip(TripRecord trip) {
    if (trip.fare.area == null && trip.status == TripStatus.cancelled) {
      return;
    }
    pendingTrips.add(trip);
    _scheduleUploads();
  }

  Future<String?> _locality(TripPoint point) async {
    try {
      final places = await Geocoding(locale: const Locale('en'))
          .placemarkFromCoordinates(point.latitude, point.longitude)
          .timeout(const Duration(seconds: 5));
      if (places.isEmpty) return null;
      final place = places.first;
      String? clean(String? value) =>
          value == null || value.trim().isEmpty ? null : value.trim();
      final city =
          clean(place.locality) ??
          clean(place.subAdministrativeArea) ??
          clean(place.administrativeArea);
      final country = clean(place.country);
      final label = <String>{
        if (city != null) city,
        if (country != null) country,
      }.join(', ');
      if (label.isEmpty) return null;
      return label.length > 160 ? label.substring(0, 160) : label;
    } catch (_) {
      return null;
    }
  }

  Future<void> _resolveLocalities(TripRecord trip) async {
    if (trip.points.isEmpty) return;
    final first = trip.points.first;
    final last = trip.points.last;
    if (first.latitude == last.latitude && first.longitude == last.longitude) {
      trip.startLocality = trip.endLocality = await _locality(first);
    } else {
      final labels = await Future.wait([_locality(first), _locality(last)]);
      trip.startLocality = labels[0];
      trip.endLocality = labels[1];
    }
  }

  Future<TripRecord> finish() => _serial(() async {
    final trip = active;
    if (trip == null) throw Exception('No active trip.');
    final now = DateTime.now().toUtc();
    _advance(now);
    running = false;
    await _stopSources();
    trip.endedAt = now.isBefore(trip.startedAt) ? trip.startedAt : now;
    trip.liveSamples.addAll(await _tracking?.stop() ?? []);
    _tracking = null;
    trackingWarning = null;
    active = null;
    await store.remove('active_trip_v5');
    await _resolveLocalities(trip);
    _queueFinishedTrip(trip);
    gpsStatus = 'GPS idle';
    unawaited(requestMapLocation(requestPermission: false));
    _sound();
    notifyListeners();
    await syncPending(silent: true);
    return trip;
  });

  Future<void> cancel() => _serial(() async {
    final trip = active;
    if (trip == null) return;
    final now = DateTime.now().toUtc();
    _advance(now);
    running = false;
    await _stopSources();
    trip.status = TripStatus.cancelled;
    trip.endedAt = now.isBefore(trip.startedAt) ? trip.startedAt : now;
    trip.liveSamples.addAll(await _tracking?.stop() ?? []);
    _tracking = null;
    trackingWarning = null;
    active = null;
    await store.remove('active_trip_v5');
    await _resolveLocalities(trip);
    _queueFinishedTrip(trip);
    gpsStatus = 'GPS idle';
    unawaited(requestMapLocation(requestPermission: false));
    notifyListeners();
    await syncPending(silent: true);
  });

  Future<void> loadPoints(TripRecord trip) async {
    if (trip.points.isNotEmpty) return;
    if (!ownsTrip(trip)) {
      throw Exception('This trip belongs to another driver.');
    }
    final credential = await fleet.token;
    if (credential == null) throw Exception('Sign in to view the route.');
    trip.points.addAll(
      await fleet.tripPoints(
        settings['api_url'] as String,
        credential,
        trip.id,
      ),
    );
  }

  Future<bool> refreshHistory() async {
    if (refreshingHistory) return false;
    final credential = await fleet.token;
    final driverId = settings['paired_driver_id'];
    if (credential == null || driverId == null) return false;
    refreshingHistory = true;
    notifyListeners();
    try {
      final address = fleet.normalizeBase(settings['api_url'] as String);
      final records = <TripRecord>[];
      var page = 1;
      while (true) {
        final response = await fleet.history(address, credential, page);
        if (credential != await fleet.token) return false;
        records.addAll(
          (response['data'] as List).map(
            (item) => TripRecord.fromFleet(
              Map<String, dynamic>.from(item as Map),
              intValue(driverId),
              address,
            ),
          ),
        );
        if (response['next_page_url'] == null) break;
        page++;
      }
      trips = records;
      return true;
    } catch (_) {
      trips = [];
      return false;
    } finally {
      refreshingHistory = false;
      notifyListeners();
    }
  }

  Future<void> deleteTrip(TripRecord trip) async {
    throw Exception('Trip history is managed on the fleet server.');
  }

  Future<void> restore(Json backup) async {
    if (active != null) {
      throw Exception('Finish or cancel the active trip before restoring.');
    }
    await store.restoreBackup(backup, settings);
    settings = {...defaults, ...?await store.read('settings')};
    notifyListeners();
  }

  Future<void> pair(String base, String credential) async {
    base = fleet.normalizeBase(base);
    final config = await fleet.config(base, credential);
    await fleet.saveToken(credential);
    await _applyFleetConfig(config, base);
    await syncPending(silent: true);
  }

  Future<void> signIn(String phone, String password) async {
    final base = fleet.normalizeBase(settings['api_url'] as String);
    if (active?.fleetAddress != null && active!.fleetAddress != base) {
      throw Exception('Finish the current trip before switching servers.');
    }
    final config = await fleet.login(base, phone, password);
    final driverId = intValue((config['driver'] as Map)['id']);
    if (active != null &&
        active!.fleetDriverId != null &&
        active!.fleetDriverId != driverId) {
      try {
        await fleet.logout(base, config['token'] as String);
      } catch (_) {}
      throw Exception('Sign in with the driver who started the current trip.');
    }
    await _applyFleetConfig(config, base);
    if (active != null && active!.fleetDriverId == null) {
      active!.fleetDriverId = driverId;
      active!.fleetAddress = base;
    }
    await fleet.saveToken(config['token'] as String);
    await updateSettings({'phone_login_session': true});
    unawaited(_loadDriverPhoto(config, base, config['token'] as String));
    sessionRejected = false;
    unawaited(refreshTools());
    unawaited(syncPending(silent: true));
  }

  Future<bool> hasSession() async {
    if (active != null) return true;
    return settings['paired_driver_id'] != null &&
        settings['phone_login_session'] == true &&
        (await fleet.token) != null &&
        !sessionRejected;
  }

  Future<void> signOut() async {
    if (active != null) {
      throw Exception('Finish or cancel the current trip first.');
    }
    final credential = await fleet.token;
    if (credential != null) {
      try {
        await fleet.logout(settings['api_url'] as String, credential);
      } catch (_) {}
    }
    await unpair();
  }

  Future<void> _applyFleetConfig(Json config, String base) async {
    final driver = Map<String, dynamic>.from(config['driver'] as Map);
    var remoteFares = (config['fares'] as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    if (remoteFares.isEmpty) throw Exception('The fleet has no fare presets.');
    final defaultId = intValue(
      config['default_fare_id'],
      intValue(remoteFares.first['id']),
    );
    final legacy = config['_fare_model'] == 'blocks-v1';
    if (legacy) {
      remoteFares = remoteFares
          .where((fare) => intValue(fare['id']) == defaultId)
          .map((fare) => Map<String, dynamic>.from(fare)..remove('area'))
          .toList();
      if (remoteFares.isEmpty) {
        throw Exception('The fleet default fare is unavailable.');
      }
    }
    final previous = intValue(settings['selected_fare_id'], defaultId);
    final chosen =
        settings['paired_driver_id'] == driver['id'] &&
            remoteFares.any((fare) => intValue(fare['id']) == previous)
        ? previous
        : defaultId;
    final selected = remoteFares.firstWhere(
      (fare) => intValue(fare['id']) == chosen,
      orElse: () => remoteFares.first,
    );
    if (!FareConfig.fromJson(selected).usesWaitingMinutes) {
      throw Exception('The fleet server needs updated fare settings.');
    }
    rateStatus = 'Rates synced';
    await updateSettings({
      'api_url': base,
      'paired_driver_id': driver['id'],
      'driver_name': driver['name'],
      'phone': driver['phone'] ?? '',
      'address': driver['address'],
      'car_type': driver['car_type'],
      'vehicle_model': driver['vehicle_model'],
      'registration': driver['registration'],
      'hotline': config['hotline'],
      'extra_charges': config['extra_charges'] ?? [],
      'fare_authorization': config['fare_authorization'],
      'fare_authorizations': config['fare_authorizations'],
      'fare_model': config['_fare_model'],
      'fares': remoteFares,
      'selected_fare_id': chosen,
    });
  }

  Future<void> unpair() async {
    driverPhoto = null;
    await fleet.clearToken();
    sessionRejected = false;
    driverTools = {};
    trips = [];
    await store.remove('driver_tools');
    await updateSettings({
      'paired_driver_id': null,
      'phone_login_session': false,
    });
    syncStatus = '';
    notifyListeners();
  }

  Future<void> _loadDriverPhoto(
    Json config,
    String base,
    String credential,
  ) async {
    final driver = config['driver'] as Map;
    final id = driver['id'];
    if (driver['has_profile_photo'] != true) {
      if (settings['paired_driver_id'] == id) {
        driverPhoto = null;
        notifyListeners();
      }
      return;
    }
    try {
      final photo = await fleet.driverPhoto(base, credential);
      if (settings['paired_driver_id'] == id &&
          await fleet.token == credential) {
        driverPhoto = photo;
        notifyListeners();
      }
    } catch (_) {
      // The meter remains available if the photo cannot be fetched.
    }
  }

  Future<void> refreshFleet({bool silent = false}) async {
    String? credential;
    try {
      final base = settings['api_url'] as String;
      credential = settings['phone_login_session'] == true
          ? await fleet.token
          : null;
      if (credential != null && credential.isNotEmpty) {
        final config = await fleet.config(base, credential);
        await _applyFleetConfig(config, base);
        unawaited(_loadDriverPhoto(config, base, credential));
        await refreshTools();
        unawaited(syncPending(silent: true));
      } else {
        await updateSettings({'hotline': await fleet.contact(base)});
      }
      if (!silent) syncStatus = 'Fleet settings refreshed.';
    } catch (error) {
      if (error is FleetRequestException &&
          (error.statusCode == 401 || error.statusCode == 403) &&
          credential != null &&
          credential == await fleet.token) {
        sessionRejected = true;
      }
      rateStatus = sessionRejected
          ? 'Sign in again to update rates'
          : settings['fare_authorization'] != null
          ? 'Using saved rates · server unavailable'
          : 'Rates unavailable';
      if (!silent) syncStatus = error.toString();
    }
    notifyListeners();
  }

  Future<void> syncPending({bool silent = false}) async {
    if (syncing || pendingTrips.isEmpty) return;
    syncing = true;
    notifyListeners();
    try {
      final credential = await fleet.token;
      final driverId = settings['paired_driver_id'];
      if (credential == null || driverId == null) {
        if (!silent) syncStatus = 'Sign in to upload pending trips.';
        return;
      }
      final address = fleet.normalizeBase(settings['api_url'] as String);
      var count = 0;
      for (final trip in List<TripRecord>.of(pendingTrips)) {
        if (trip.fareAuthorization == null ||
            trip.fleetDriverId != intValue(driverId) ||
            trip.fleetAddress != address) {
          continue;
        }
        await fleet.submit(address, credential, trip);
        trip.synced = true;
        pendingTrips.remove(trip);
        count++;
      }
      if (!silent) syncStatus = '$count trips uploaded.';
    } catch (error) {
      syncStatus = 'Trip upload pending. Keep the app open until connected.';
    } finally {
      syncing = false;
      if (pendingTrips.isEmpty) {
        _retryUploads?.cancel();
        _retryUploads = null;
      }
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _retryUploads?.cancel();
    _mapFreshnessTimer?.cancel();
    _location?.cancel();
    _mapVisible = false;
    _mapGeneration++;
    _mapLocation?.cancel();
    super.dispose();
  }
}
