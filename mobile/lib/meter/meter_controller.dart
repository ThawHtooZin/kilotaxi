import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../data/local_store.dart';
import '../data/models.dart';
import '../services/fleet_service.dart';
import 'gps_quality.dart';

class MeterController extends ChangeNotifier {
  static const productionApiBase = 'https://kilotaxiapi.protechmm.com/api/v1';
  final LocalStore store;
  final FleetService fleet;
  final bool preview;
  MeterController(this.store, this.fleet, {this.preview = false});

  Json settings = {};
  List<TripRecord> trips = [];
  TripRecord? active;
  bool running = false;
  bool syncing = false;
  bool sessionRejected = false;
  String gpsStatus = 'Waiting for GPS';
  String syncStatus = '';
  String rateStatus = 'Checking rates';
  double? speedKph;
  DateTime? _lastTick;
  DateTime? _lastFixAt;
  Position? _lastPosition;
  Position? _movementAnchor;
  TripPoint? _lastPoint;
  bool _breakNext = false;
  StreamSubscription<Position>? _location;
  Timer? _timer;
  Future<void> _queue = Future.value();

  static Json get defaults => {
    'driver_name': '',
    'phone': '',
    'vehicle_model': '',
    'registration': '',
    'group_name': '',
    'receipt_header': 'Kilo Taxi',
    'receipt_footer': 'Thank you',
    'language': 'en',
    'dark': false,
    'wake_lock': true,
    'sound': true,
    'hotline': null,
    'extra_charges': [],
    'fares': [const FareConfig().toJson()],
    'selected_fare_id': 0,
    'api_url': const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: kDebugMode
          ? 'http://127.0.0.1:8000/api/v1'
          : productionApiBase,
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

  Future<void> initialize() async {
    await store.open();
    settings = {...defaults, ...?await store.read('settings')};
    const configuredApi = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: kDebugMode ? '' : productionApiBase,
    );
    if (configuredApi.isNotEmpty && settings['api_url'] != configuredApi) {
      if (!preview) await fleet.clearToken();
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
    if (!preview && settings['phone_login_session'] != true) {
      try {
        await fleet.clearToken();
      } catch (_) {}
    }
    if (preview) {
      settings = {
        ...settings,
        'driver_name': 'Preview driver',
        'paired_driver_id': -1,
        'selected_fare_id': 0,
        'fares': [const FareConfig().toJson()],
        'extra_charges': [
          {'id': 1, 'label': '+1 passenger', 'amount': 500},
          {'id': 2, 'label': '+2 passengers', 'amount': 1000},
          {'id': 3, 'label': 'Extra luggage', 'amount': 500},
          {'id': 4, 'label': 'Heavy load', 'amount': 1000},
        ],
      };
    }
    active = await store.active();
    trips = await store.trips();
    if (active != null) gpsStatus = 'Trip recovered. Resume when ready.';
    notifyListeners();
    if (!preview) unawaited(refreshFleet(silent: true));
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

  Future<void> start() async {
    await _permission();
    await _startTrip(boarded: true);
  }

  Future<void> startWaiting() async {
    if (!preview) await refreshFleet(silent: true);
    if (sessionRejected) {
      throw Exception('Your driver session has expired. Sign in again.');
    }
    if (!preview && settings['fare_authorization'] == null) {
      throw Exception(
        'Connect to the fleet server to download the fare settings.',
      );
    }
    if (!selectedFare.usesWaitingBlocks) {
      throw Exception('Connect to the fleet server to update fare settings.');
    }
    await _startTrip(boarded: false);
  }

  Future<void> _startTrip({required bool boarded}) async {
    await _serial(() async {
      if (active != null) throw Exception('A trip is already active.');
      active = TripRecord(
        id: const Uuid().v4(),
        startedAt: DateTime.now().toUtc(),
        fare: selectedFare,
        boarded: boarded,
        fareAuthorization: settings['fare_authorization'] as String?,
        fleetDriverId: settings['paired_driver_id'] == null
            ? null
            : intValue(settings['paired_driver_id']),
        fleetAddress: settings['paired_driver_id'] == null || preview
            ? null
            : fleet.normalizeBase(settings['api_url'] as String),
      );
      await store.saveActive(active!);
      _activate();
      _sound();
      notifyListeners();
    });
  }

  Future<void> resume() async {
    if (active?.boarded != false) await _permission();
    await _serial(() async {
      if (active == null || running) return;
      _activate();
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
    if (!active!.boarded) {
      gpsStatus = 'Waiting for passenger';
      _startClock();
      unawaited(_wakeLock());
      return;
    }
    gpsStatus = 'Waiting for GPS';
    final LocationSettings locationSettings;
    if (Platform.isAndroid) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Kilo Taxi trip',
          notificationText: 'Location is used to calculate your fare.',
          setOngoing: true,
          enableWakeLock: true,
        ),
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
                if (!running || active == null) return;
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
          if (active!.boarded &&
              (_lastFixAt == null ||
                  DateTime.now().toUtc().difference(_lastFixAt!).inSeconds >
                      15)) {
            gpsStatus = 'Waiting for GPS';
            speedKph = null;
          }
          await store.saveActive(active!);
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
      await store.saveActive(active!);
      _activate();
      _sound();
      notifyListeners();
    });
  }

  void _advance(DateTime now) {
    if (!running || active == null || _lastTick == null) return;
    final from = _lastTick!;
    final elapsed = math.max(0, now.difference(from).inMilliseconds);
    active!.activeMs += elapsed;
    if (!active!.boarded) active!.waitingMs += elapsed;
    _lastTick = now;
  }

  Future<void> _position(Position position) async {
    final now = DateTime.now().toUtc();
    _advance(now);
    final time = position.timestamp.toUtc();
    if (position.accuracy <= 0 ||
        position.accuracy > maximumGpsAccuracyMeters ||
        now.difference(time).inSeconds > 20 ||
        time.difference(now).inSeconds > 5) {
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
      gpsStatus = 'Waiting for movement';
      notifyListeners();
      return;
    }
    _movementAnchor = position;
    if ((speedKph ?? 0) < 3 && movementSpeed != null) speedKph = movementSpeed;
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
    await store.saveActive(active!, point: point);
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
    await store.saveActive(active!);
    _sound();
    notifyListeners();
  });

  Future<void> addCharge(String label, int amount) => _serial(() async {
    if (active == null || amount <= 0 || label.trim().isEmpty) return;
    if (active!.extras.length >= 50) {
      throw Exception('A trip can contain up to 50 extra charges.');
    }
    active!.extras.add({'label': label.trim(), 'amount': amount});
    await store.saveActive(active!);
    notifyListeners();
  });

  Future<void> removeCharge(int index) => _serial(() async {
    final trip = active;
    if (trip == null || index < 0 || index >= trip.extras.length) return;
    trip.extras.removeAt(index);
    await store.saveActive(trip);
    notifyListeners();
  });

  Future<TripRecord> finish() => _serial(() async {
    final trip = active;
    if (trip == null) throw Exception('No active trip.');
    final now = DateTime.now().toUtc();
    _advance(now);
    running = false;
    await _stopSources();
    trip.endedAt = now.isBefore(trip.startedAt) ? trip.startedAt : now;
    await store.finish(trip);
    active = null;
    gpsStatus = 'GPS idle';
    trips = await store.trips();
    _sound();
    notifyListeners();
    unawaited(syncPending(silent: true));
    return trip;
  });

  Future<void> cancel() => _serial(() async {
    final trip = active;
    if (trip == null) return;
    running = false;
    await _stopSources();
    await store.cancel(trip);
    active = null;
    gpsStatus = 'GPS idle';
    notifyListeners();
  });

  Future<void> loadPoints(TripRecord trip) async {
    if (trip.points.isEmpty) trip.points.addAll(await store.points(trip.id));
  }

  Future<void> deleteTrip(TripRecord trip) async {
    await store.deleteTrip(trip.id);
    trips = await store.trips();
    notifyListeners();
  }

  Future<void> restore(Json backup) async {
    if (active != null) {
      throw Exception('Finish or cancel the active trip before restoring.');
    }
    await store.restoreBackup(backup, settings);
    settings = {...defaults, ...?await store.read('settings')};
    trips = await store.trips();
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
      await store.saveActive(active!);
    }
    await fleet.saveToken(config['token'] as String);
    await updateSettings({'phone_login_session': true});
    sessionRejected = false;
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
    final remoteFares = (config['fares'] as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    if (remoteFares.isEmpty) throw Exception('The fleet has no fare presets.');
    final chosen = intValue(
      config['default_fare_id'],
      intValue(remoteFares.first['id']),
    );
    final selected = remoteFares.firstWhere(
      (fare) => intValue(fare['id']) == chosen,
      orElse: () => remoteFares.first,
    );
    if (!FareConfig.fromJson(selected).usesWaitingBlocks) {
      throw Exception('The fleet server needs updated fare settings.');
    }
    rateStatus = 'Rates synced';
    await updateSettings({
      'api_url': base,
      'paired_driver_id': driver['id'],
      'driver_name': driver['name'],
      'phone': driver['phone'] ?? '',
      'vehicle_model': driver['vehicle_model'],
      'registration': driver['registration'],
      'hotline': config['hotline'],
      'extra_charges': config['extra_charges'] ?? [],
      'fare_authorization': config['fare_authorization'],
      'fares': remoteFares,
      'selected_fare_id': chosen,
    });
  }

  Future<void> unpair() async {
    await fleet.clearToken();
    sessionRejected = false;
    await updateSettings({
      'paired_driver_id': null,
      'phone_login_session': false,
    });
    syncStatus = '';
    notifyListeners();
  }

  Future<void> refreshFleet({bool silent = false}) async {
    String? credential;
    try {
      final base = settings['api_url'] as String;
      credential = settings['phone_login_session'] == true
          ? await fleet.token
          : null;
      if (credential != null && credential.isNotEmpty) {
        await _applyFleetConfig(await fleet.config(base, credential), base);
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
    if (syncing || preview) return;
    syncing = true;
    notifyListeners();
    try {
      final credential = await fleet.token;
      final driverId = settings['paired_driver_id'];
      if (credential == null || driverId == null) {
        if (!silent) syncStatus = 'Pair a driver device first.';
        return;
      }
      final address = fleet.normalizeBase(settings['api_url'] as String);
      var count = 0;
      for (final trip in await store.trips()) {
        if (trip.synced ||
            trip.fareAuthorization == null ||
            trip.fleetDriverId != intValue(driverId) ||
            trip.fleetAddress != address) {
          continue;
        }
        await loadPoints(trip);
        await fleet.submit(address, credential, trip);
        await store.markSynced(trip.id);
        count++;
      }
      trips = await store.trips();
      if (!silent) syncStatus = '$count trips submitted.';
    } catch (error) {
      if (!silent) syncStatus = error.toString();
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _location?.cancel();
    super.dispose();
  }
}
