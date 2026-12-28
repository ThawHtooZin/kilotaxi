import 'dart:math' as math;

typedef Json = Map<String, dynamic>;

int intValue(dynamic value, [int fallback = 0]) => value is num
    ? value.toInt()
    : int.tryParse(value?.toString() ?? '') ?? fallback;

class FareConfig {
  final int id;
  final String name;
  final String? area;
  final List<Json>? timeRules;
  final int baseFare;
  final int perKm;
  final int? waitingBlockMinutes;
  final int? waitingBlockAmount;
  final int? waitingPerMinute;
  final int? waitingFreeMinutes;
  // Retained for trips created by earlier app versions.
  final int perWaitMinute;
  final int? minimumFare;
  final int waitingKph;
  final int rounding;

  const FareConfig({
    this.id = 0,
    this.name = 'Default',
    this.area,
    this.timeRules,
    this.baseFare = 1500,
    this.perKm = 700,
    this.waitingBlockMinutes,
    this.waitingBlockAmount,
    int? waitingPerMinute = 200,
    this.waitingFreeMinutes = 10,
    this.perWaitMinute = 100,
    this.minimumFare,
    this.waitingKph = 5,
    this.rounding = 50,
  }) : waitingPerMinute = waitingBlockMinutes == null ? waitingPerMinute : null;

  factory FareConfig.fromJson(Json json) {
    final blocks = json['waiting_block_minutes'] != null;
    final minutes = json['waiting_per_minute'] != null;
    return FareConfig(
      id: intValue(json['id']),
      name: json['name'] as String? ?? 'Default',
      area: json['area'] as String?,
      timeRules: (json['time_rules'] as List?)
          ?.map((rule) => Map<String, dynamic>.from(rule as Map))
          .toList(),
      baseFare: intValue(json['base_fare'], 1500),
      perKm: intValue(json['per_km'], 700),
      waitingBlockMinutes: blocks
          ? math.max(1, intValue(json['waiting_block_minutes'], 5))
          : null,
      waitingBlockAmount: blocks
          ? intValue(json['waiting_block_amount'], 1000)
          : null,
      waitingPerMinute: minutes ? intValue(json['waiting_per_minute']) : null,
      waitingFreeMinutes: json['waiting_free_minutes'] == null
          ? null
          : intValue(json['waiting_free_minutes']),
      perWaitMinute: intValue(json['per_wait_minute'], 100),
      minimumFare: !blocks && !minutes && json['minimum_fare'] != null
          ? intValue(json['minimum_fare'])
          : null,
      waitingKph: intValue(json['waiting_kph'], 5),
      rounding: math.max(
        1,
        intValue(
          json['rounding'],
          minutes
              ? 50
              : blocks
              ? 1
              : 100,
        ),
      ),
    );
  }

  bool get usesWaitingBlocks =>
      waitingBlockMinutes != null && waitingBlockAmount != null;
  bool get usesWaitingMinutes => waitingPerMinute != null;

  Json get snapshot => {
    'name': name,
    if (area != null) 'area': area,
    if (timeRules != null) 'time_rules': timeRules,
    'base_fare': baseFare,
    'per_km': perKm,
    if (usesWaitingMinutes) ...{
      'waiting_per_minute': waitingPerMinute,
      if (waitingFreeMinutes != null)
        'waiting_free_minutes': waitingFreeMinutes,
    } else if (usesWaitingBlocks) ...{
      'waiting_block_minutes': waitingBlockMinutes,
      'waiting_block_amount': waitingBlockAmount,
    } else ...{
      'per_wait_minute': perWaitMinute,
      'minimum_fare': minimumFare,
      'waiting_kph': waitingKph,
    },
    'rounding': rounding,
  };

  int get initialTotal {
    final amount = usesWaitingMinutes || usesWaitingBlocks
        ? baseFare
        : math.max(baseFare, minimumFare ?? 0);
    return ((amount + rounding - 1) ~/ rounding) * rounding;
  }

  Json toJson() => {'id': id, ...snapshot};
}

class TripPoint {
  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime time;
  final bool breakBefore;

  const TripPoint(
    this.latitude,
    this.longitude,
    this.accuracy,
    this.time, {
    this.breakBefore = false,
  });

  factory TripPoint.fromJson(Json json) => TripPoint(
    (json['lat'] as num).toDouble(),
    (json['lng'] as num).toDouble(),
    (json['accuracy'] as num).toDouble(),
    DateTime.parse(json['time'] as String),
    breakBefore: json['break_before'] == true,
  );

  Json toJson() => {
    'lat': latitude,
    'lng': longitude,
    'accuracy': accuracy,
    'time': time.toUtc().toIso8601String(),
    'break_before': breakBefore,
  };
}

enum TripStatus { completed, cancelled }

class TripRecord {
  final String id;
  final DateTime startedAt;
  DateTime? endedAt;
  TripStatus status;
  final FareConfig fare;
  final Json? recordedBreakdown;
  final int? recordedTotal;
  // Only used to finish trips recovered from older installations.
  final Json? legacySnapshot;
  double distanceMeters;
  double? maxSpeedKph;
  String? startLocality;
  String? endLocality;
  int activeMs;
  int waitingMs;
  bool boarded;
  bool waitingDuringTrip;
  bool get isWaiting => !boarded || waitingDuringTrip;
  bool synced = false;
  int? fleetDriverId;
  String? fleetAddress;
  String? fareAuthorization;
  final List<Json> extras;
  final List<TripPoint> points;

  TripRecord({
    required this.id,
    required this.startedAt,
    required this.fare,
    this.recordedBreakdown,
    this.recordedTotal,
    this.legacySnapshot,
    this.endedAt,
    this.status = TripStatus.completed,
    this.distanceMeters = 0,
    this.maxSpeedKph,
    this.startLocality,
    this.endLocality,
    this.activeMs = 0,
    this.waitingMs = 0,
    this.boarded = true,
    this.waitingDuringTrip = false,
    List<Json>? extras,
    List<TripPoint>? points,
    this.fleetDriverId,
    this.fleetAddress,
    this.fareAuthorization,
  }) : extras = extras ?? [],
       points = points ?? [];

  Json get breakdown {
    if (recordedBreakdown != null) return recordedBreakdown!;
    final base = fare.baseFare;
    final billableMeters = math.max(
      0,
      distanceMeters.round() - intValue(legacySnapshot?['included_meters']),
    );
    final distance = (billableMeters * fare.perKm / 1000).round();
    final waiting = fare.usesWaitingMinutes
        ? math.max(0, waitingMs ~/ 60000 - (fare.waitingFreeMinutes ?? 0)) *
              fare.waitingPerMinute!
        : fare.usesWaitingBlocks
        ? (waitingMs ~/ (fare.waitingBlockMinutes! * 60000)) *
              fare.waitingBlockAmount!
        : ((waitingMs ~/ 1000) * fare.perWaitMinute / 60).round();
    final extra = extras.fold<int>(
      0,
      (sum, item) => sum + intValue(item['amount']),
    );
    final time = timeCharge;
    final subtotal = base + distance + waiting + extra + time;
    final minimum = fare.usesWaitingMinutes || fare.usesWaitingBlocks
        ? subtotal
        : math.max(subtotal, fare.minimumFare ?? 0);
    final total =
        ((minimum + fare.rounding - 1) ~/ fare.rounding) * fare.rounding;
    return {
      'base_mmk': base,
      'distance_mmk': distance,
      'waiting_mmk': waiting,
      'extras_mmk': extra,
      if (fare.timeRules != null) 'time_mmk': time,
      'adjustment_mmk': total - subtotal,
    };
  }

  int get timeCharge {
    final rules = fare.timeRules;
    if (rules == null) return 0;
    final start = startedAt.millisecondsSinceEpoch ~/ 1000 + 23400;
    final end =
        (endedAt ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000 + 23400;
    final day = (start ~/ 86400) * 86400;
    var amount = 0;
    for (final rule in rules) {
      final from = intValue(rule['start_minute']);
      final to = intValue(rule['end_minute']);
      var window = day + from * 60;
      if (window > start) window -= 86400;
      final length = ((to - from + 1440) % 1440) * 60;
      if (start < window + length || end >= window + 86400) {
        amount += intValue(rule['amount']);
      }
    }
    return amount;
  }

  int get total =>
      recordedTotal ??
      breakdown.values.fold<int>(0, (sum, value) => sum + intValue(value));

  factory TripRecord.fromJson(Json json) => TripRecord(
    id: json['id'] as String,
    startedAt: DateTime.parse(json['started_at'] as String),
    endedAt: json['ended_at'] == null
        ? null
        : DateTime.parse(json['ended_at'] as String),
    status: json['status'] == 'cancelled'
        ? TripStatus.cancelled
        : TripStatus.completed,
    fare: FareConfig.fromJson(Map<String, dynamic>.from(json['fare'] as Map)),
    legacySnapshot: (json['fare'] as Map).containsKey('included_meters')
        ? (Map<String, dynamic>.from(json['fare'] as Map)..remove('id'))
        : null,
    recordedBreakdown: json['recorded_breakdown'] == null
        ? null
        : Map<String, dynamic>.from(json['recorded_breakdown'] as Map),
    recordedTotal: json['recorded_total'] == null
        ? null
        : intValue(json['recorded_total']),
    distanceMeters: (json['distance_m'] as num).toDouble(),
    maxSpeedKph: (json['max_speed_kph'] as num?)?.toDouble(),
    startLocality: json['start_locality'] as String?,
    endLocality: json['end_locality'] as String?,
    activeMs: intValue(json['active_ms']),
    waitingMs: intValue(json['waiting_ms']),
    boarded: json['boarded'] != false,
    waitingDuringTrip: json['waiting_during_trip'] == true,
    fleetDriverId: json['fleet_driver_id'] == null
        ? null
        : intValue(json['fleet_driver_id']),
    fleetAddress: json['fleet_address'] as String?,
    fareAuthorization: json['fare_authorization'] as String?,
    extras: (json['extras'] as List? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList(),
    points: (json['points'] as List? ?? [])
        .map(
          (item) => TripPoint.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(),
  );

  factory TripRecord.fromFleet(Json json, int driverId, String address) =>
      TripRecord(
        id: json['client_id'] as String,
        startedAt: DateTime.parse(json['started_at'] as String),
        endedAt: DateTime.parse(json['ended_at'] as String),
        status: json['status'] == 'cancelled'
            ? TripStatus.cancelled
            : TripStatus.completed,
        fare: FareConfig.fromJson(
          Map<String, dynamic>.from(json['fare_snapshot'] as Map),
        ),
        recordedBreakdown: json['breakdown'] == null
            ? null
            : Map<String, dynamic>.from(json['breakdown'] as Map),
        recordedTotal: json['total_mmk'] == null
            ? null
            : intValue(json['total_mmk']),
        distanceMeters: (json['distance_m'] as num).toDouble(),
        maxSpeedKph: (json['max_speed_kph'] as num?)?.toDouble(),
        startLocality: json['start_locality'] as String?,
        endLocality: json['end_locality'] as String?,
        activeMs: intValue(json['active_seconds']) * 1000,
        waitingMs: intValue(json['waiting_seconds']) * 1000,
        extras: (json['extras'] as List? ?? [])
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList(),
        fleetDriverId: driverId,
        fleetAddress: address,
      );

  Json toJson({bool includePoints = false}) => {
    'id': id,
    'started_at': startedAt.toUtc().toIso8601String(),
    'ended_at': endedAt?.toUtc().toIso8601String(),
    'status': status.name,
    'fare': legacySnapshot == null
        ? fare.toJson()
        : {'id': fare.id, ...legacySnapshot!},
    if (recordedBreakdown != null) 'recorded_breakdown': recordedBreakdown,
    if (recordedTotal != null) 'recorded_total': recordedTotal,
    'distance_m': distanceMeters,
    'max_speed_kph': maxSpeedKph,
    'start_locality': startLocality,
    'end_locality': endLocality,
    'active_ms': activeMs,
    'waiting_ms': waitingMs,
    'boarded': boarded,
    'waiting_during_trip': waitingDuringTrip,
    'extras': extras,
    'fleet_driver_id': fleetDriverId,
    'fleet_address': fleetAddress,
    'fare_authorization': fareAuthorization,
    if (includePoints) 'points': points.map((point) => point.toJson()).toList(),
  };

  Json submission() => {
    'client_id': id,
    'status': status.name,
    'started_at': startedAt.toUtc().toIso8601String(),
    'ended_at': endedAt!.toUtc().toIso8601String(),
    'distance_m': distanceMeters.round(),
    'max_speed_kph': maxSpeedKph,
    'start_locality': startLocality,
    'end_locality': endLocality,
    'active_seconds': activeMs ~/ 1000,
    'waiting_seconds': waitingMs ~/ 1000,
    'total_mmk': total,
    'breakdown': breakdown,
    'extras': extras,
    'fare_snapshot': legacySnapshot ?? fare.snapshot,
    'fare_authorization': fareAuthorization,
    'route_points': points.map((point) => point.toJson()).toList(),
  };
}
