# Design Decisions

## Offline meter

Use local SQLite for trip records, settings and recovery. Keep fare arithmetic separate from widgets. A crash restores an active trip paused so time while the process was stopped is never billed. Accept location fixes only when recent and sufficiently accurate. Count waiting only between recent valid fixes. Platform background execution can stop after a user force quits the app.

## Fleet connection

Issue a scoped device credential to each driver. Send completed totals with a client generated identifier. The server returns the same record on retry. Keep location coordinates on the device. Pairing and network access are optional for operating the meter.

## Maps and printing

Use flutter_map with OpenStreetMap attribution. Tiles need a connection and must follow the tile service policy. Do not prefetch offline tiles from the public service. Use Bluetooth Low Energy with a configured writable characteristic for compatible ESC/POS printers. Printer encodings vary by model.

Sources [Geolocator](https://pub.dev/packages/geolocator), [flutter_map](https://pub.dev/packages/flutter_map), [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/), [Reactive BLE](https://pub.dev/packages/flutter_reactive_ble).

## Dashboard

Use Tailwind CSS with the Dhamma School reference palette and navigation structure. Provide an overview, driver management, trip history, fare presets and hotline settings. Authentication uses scoped Sanctum tokens. Aggregate only submitted records.
