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

  Future<void> remove(String key) async {
    await db.delete('values_store', where: 'key = ?', whereArgs: [key]);
  }

  // Move records from older installations into memory before removing the old cache.
  Future<({TripRecord? active, List<TripRecord> pending})>
  recoverLegacyTrips() async {
    return db.transaction((transaction) async {
      final tables = await transaction.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('trips', 'points')",
      );
      final names = tables.map((row) => row['name']).toSet();
      Future<void> attachPoints(TripRecord trip) async {
        if (!names.contains('points')) return;
        final rows = await transaction.query(
          'points',
          where: 'trip_id = ?',
          whereArgs: [trip.id],
          orderBy: 'id',
        );
        for (final row in rows) {
          trip.points.add(
            TripPoint.fromJson(
              Map<String, dynamic>.from(
                jsonDecode(row['payload'] as String) as Map,
              ),
            ),
          );
        }
      }

      TripRecord? active;
      final activeRows = await transaction.query(
        'values_store',
        where: 'key = ?',
        whereArgs: ['active'],
      );
      if (activeRows.isNotEmpty) {
        active = TripRecord.fromJson(
          Map<String, dynamic>.from(
            jsonDecode(activeRows.first['value'] as String) as Map,
          ),
        );
        await attachPoints(active);
      }
      final pending = <TripRecord>[];
      if (names.contains('trips')) {
        final rows = await transaction.query('trips', where: 'synced = 0');
        for (final row in rows) {
          final trip = TripRecord.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(row['payload'] as String) as Map,
            ),
          );
          await attachPoints(trip);
          pending.add(trip);
        }
      }
      if (names.contains('points')) {
        await transaction.execute('DROP TABLE points');
      }
      if (names.contains('trips')) {
        await transaction.execute('DROP TABLE trips');
      }
      await transaction.delete(
        'values_store',
        where: 'key IN (?, ?)',
        whereArgs: ['active', 'pre_restore_backup'],
      );
      return (active: active, pending: pending);
    });
  }

  Future<Json> exportBackup(Json settings) async => {
    'version': 2,
    'settings': {
      for (final key in ['language', 'wake_lock', 'sound', 'dark'])
        if (settings.containsKey(key)) key: settings[key],
    },
  };

  Future<void> restoreBackup(Json backup, Json currentSettings) async {
    if (backup['version'] != 2 || backup['settings'] is! Map) {
      throw const FormatException(
        'Only settings backups without trip data can be restored.',
      );
    }
    final values = Map<String, dynamic>.from(backup['settings'] as Map);
    final preferences = <String, dynamic>{};
    for (final key in ['language', 'wake_lock', 'sound', 'dark']) {
      if (key == 'language' && ['en', 'my'].contains(values[key])) {
        preferences[key] = values[key];
      } else if (key != 'language' && values[key] is bool) {
        preferences[key] = values[key];
      }
    }
    await write('settings', {...currentSettings, ...preferences});
  }
}
