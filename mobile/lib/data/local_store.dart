import 'dart:convert';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'models.dart';

class LocalStore {
  final String databaseName;
  LocalStore({this.databaseName = 'kilo_taxi.db'});

  late final Database db;

  Future<void> open() async {
    db = await openDatabase(
      path.join(await getDatabasesPath(), databaseName),
      version: 1,
      onCreate: (database, version) async {
        await database.execute(
          'CREATE TABLE values_store (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
        await database.execute(
          'CREATE TABLE trips (id TEXT PRIMARY KEY, ended_at TEXT NOT NULL, payload TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0)',
        );
        await database.execute(
          'CREATE TABLE points (id INTEGER PRIMARY KEY AUTOINCREMENT, trip_id TEXT NOT NULL, payload TEXT NOT NULL)',
        );
        await database.execute(
          'CREATE INDEX points_trip ON points(trip_id, id)',
        );
      },
    );
  }

  Future<void> close() => db.close();

  Future<Json?> read(String key) async {
    final rows = await db.query(
      'values_store',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(
      jsonDecode(rows.first['value'] as String) as Map,
    );
  }

  Future<void> write(String key, Json value) async {
    await db.insert('values_store', {
      'key': key,
      'value': jsonEncode(value),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<TripPoint>> points(String id) async {
    final rows = await db.query(
      'points',
      where: 'trip_id = ?',
      whereArgs: [id],
      orderBy: 'id',
    );
    return rows
        .map(
          (row) => TripPoint.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(row['payload'] as String) as Map,
            ),
          ),
        )
        .toList();
  }

  Future<TripRecord?> active() async {
    final data = await read('active');
    if (data == null) return null;
    final trip = TripRecord.fromJson(data);
    trip.points.addAll(await points(trip.id));
    return trip;
  }

  Future<void> saveActive(TripRecord trip, {TripPoint? point}) async {
    await db.transaction((transaction) async {
      await transaction.insert('values_store', {
        'key': 'active',
        'value': jsonEncode(trip.toJson()),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (point != null) {
        await transaction.insert('points', {
          'trip_id': trip.id,
          'payload': jsonEncode(point.toJson()),
        });
      }
    });
  }

  Future<void> finish(TripRecord trip) async {
    await db.transaction((transaction) async {
      await transaction.insert('trips', {
        'id': trip.id,
        'ended_at': trip.endedAt!.toUtc().toIso8601String(),
        'payload': jsonEncode(trip.toJson()),
        'synced': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await transaction.delete(
        'values_store',
        where: 'key = ?',
        whereArgs: ['active'],
      );
    });
  }

  Future<void> cancel(TripRecord trip) async {
    await db.transaction((transaction) async {
      await transaction.delete(
        'values_store',
        where: 'key = ?',
        whereArgs: ['active'],
      );
      await transaction.delete(
        'points',
        where: 'trip_id = ?',
        whereArgs: [trip.id],
      );
    });
  }

  Future<List<TripRecord>> trips() async {
    final rows = await db.query('trips', orderBy: 'ended_at DESC');
    return rows.map((row) {
      final trip = TripRecord.fromJson(
        Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map),
      );
      trip.synced = row['synced'] == 1;
      return trip;
    }).toList();
  }

  Future<void> markSynced(String id) async {
    await db.update('trips', {'synced': 1}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteTrip(String id) async {
    await db.transaction((transaction) async {
      await transaction.delete('trips', where: 'id = ?', whereArgs: [id]);
      await transaction.delete('points', where: 'trip_id = ?', whereArgs: [id]);
    });
  }

  Future<Json> exportBackup(Json settings) async {
    final records = <Json>[];
    for (final trip in await trips()) {
      trip.points.addAll(await points(trip.id));
      records.add({...trip.toJson(includePoints: true), 'synced': trip.synced});
    }
    return {'version': 1, 'settings': settings, 'trips': records};
  }

  Future<void> restoreBackup(Json backup, Json currentSettings) async {
    if (backup['version'] != 1 ||
        backup['settings'] is! Map ||
        backup['trips'] is! List) {
      throw const FormatException('Invalid backup format.');
    }
    final settings = Map<String, dynamic>.from(backup['settings'] as Map);
    // A backup must never change this installation's fleet identity.
    settings['paired_driver_id'] = currentSettings['paired_driver_id'];
    settings['api_url'] = currentSettings['api_url'];
    for (final key in [
      'driver_name',
      'phone',
      'vehicle_model',
      'registration',
      'group_name',
      'group_logo',
      'receipt_header',
      'receipt_footer',
      'language',
      'printer_device',
      'printer_name',
      'printer_service',
      'printer_characteristic',
      'support_contact',
      'hotline',
    ]) {
      if (settings[key] != null && settings[key] is! String) {
        throw const FormatException('Invalid setting in backup.');
      }
    }
    for (final key in ['dark', 'wake_lock', 'sound']) {
      if (settings.containsKey(key) && settings[key] is! bool) {
        throw const FormatException('Invalid preference in backup.');
      }
    }
    void validateFare(dynamic raw) {
      if (raw is! Map ||
          raw['id'] is! int ||
          raw['name'] is! String ||
          (raw['name'] as String).trim().isEmpty ||
          (raw['name'] as String).length > 100) {
        throw const FormatException('Invalid fare preset in backup.');
      }
      final blocks = raw['waiting_block_minutes'] != null;
      for (final key in [
        'base_fare',
        'included_meters',
        'per_km',
        'rounding',
        if (blocks) ...[
          'waiting_block_minutes',
          'waiting_block_amount',
        ] else ...[
          'per_wait_minute',
          'waiting_kph',
        ],
      ]) {
        if (raw[key] is! int ||
            (raw[key] as int) <
                (['rounding', 'waiting_block_minutes'].contains(key) ? 1 : 0)) {
          throw const FormatException('Invalid fare preset in backup.');
        }
      }
      if (!blocks &&
          raw['minimum_fare'] != null &&
          (raw['minimum_fare'] is! int || (raw['minimum_fare'] as int) < 0)) {
        throw const FormatException('Invalid fare preset in backup.');
      }
    }

    final rawTrips = backup['trips'] as List;
    final records = rawTrips.map((item) {
      final json = Map<String, dynamic>.from(item as Map);
      validateFare(json['fare']);
      json['fleet_driver_id'] = null;
      json['fleet_address'] = null;
      final trip = TripRecord.fromJson(json);
      if (trip.endedAt == null ||
          trip.endedAt!.isBefore(trip.startedAt) ||
          trip.id.isEmpty ||
          !trip.distanceMeters.isFinite ||
          trip.distanceMeters < 0 ||
          trip.activeMs < 0 ||
          trip.waitingMs < 0 ||
          trip.waitingMs > trip.activeMs ||
          trip.extras.length > 50 ||
          trip.extras.any(
            (extra) =>
                extra['label'] is! String ||
                (extra['label'] as String).length > 100 ||
                extra['amount'] is! int ||
                intValue(extra['amount']) <= 0 ||
                intValue(extra['amount']) > 10000000,
          ) ||
          trip.points.any(
            (point) =>
                !point.latitude.isFinite ||
                !point.longitude.isFinite ||
                point.latitude.abs() > 90 ||
                point.longitude.abs() > 180 ||
                !point.accuracy.isFinite ||
                point.accuracy <= 0,
          )) {
        throw const FormatException('Invalid trip in backup.');
      }
      trip.synced = json['synced'] == true;
      return trip;
    }).toList();
    if (records.map((trip) => trip.id).toSet().length != records.length) {
      throw const FormatException('Duplicate trip identifiers in backup.');
    }
    if (settings['fares'] is! List || (settings['fares'] as List).isEmpty) {
      throw const FormatException('Backup has no fare presets.');
    }
    for (final item in settings['fares'] as List) {
      validateFare(item);
      final fare = FareConfig.fromJson(Map<String, dynamic>.from(item as Map));
      if (fare.name.trim().isEmpty ||
          fare.baseFare < 0 ||
          fare.includedMeters < 0 ||
          fare.perKm < 0 ||
          fare.perWaitMinute < 0 ||
          (fare.minimumFare ?? 0) < 0 ||
          fare.waitingKph < 0 ||
          fare.rounding < 1) {
        throw const FormatException('Invalid fare preset in backup.');
      }
    }
    final previous = await exportBackup(currentSettings);
    await db.transaction((transaction) async {
      await transaction.insert('values_store', {
        'key': 'pre_restore_backup',
        'value': jsonEncode(previous),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await transaction.insert('values_store', {
        'key': 'settings',
        'value': jsonEncode(settings),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      for (final trip in records) {
        await transaction.insert('trips', {
          'id': trip.id,
          'ended_at': trip.endedAt!.toUtc().toIso8601String(),
          'payload': jsonEncode(trip.toJson()),
          'synced': trip.synced ? 1 : 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await transaction.delete(
          'points',
          where: 'trip_id = ?',
          whereArgs: [trip.id],
        );
        for (final point in trip.points) {
          await transaction.insert('points', {
            'trip_id': trip.id,
            'payload': jsonEncode(point.toJson()),
          });
        }
      }
    });
  }
}
