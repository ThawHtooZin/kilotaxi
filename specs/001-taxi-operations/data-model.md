# Data Model

## Driver and vehicle

Driver has an integer server ID, name, phone, vehicle model, registration, enabled state and scoped device token. The token is shown once on issue. Disabling or replacing a token revokes access. Vehicle details belong to the driver for this release.

## Trip

Trip has a unique client UUID, driver ID, start and end timestamps, distance in metres, active and waiting seconds, integer MMK total, fare breakdown, extras and an immutable fare snapshot. A repeated submission for the same driver and UUID returns the existing record. Conflicting data is rejected.

## TripLocation

Local ordered coordinates contain latitude, longitude, accuracy and timestamp. They belong to a local trip and never leave the phone.

## FareConfiguration

A named preset has a base fare, included metres, rate per kilometre, waiting block duration in minutes, charge per completed block and rounding increment in MMK. Values are nonnegative. Block duration and rounding must be positive. A default preset is available locally.

## AppSettings

Local settings include profile, selected preset, language, appearance, wake lock, sound, receipt header and footer, printer configuration, cached hotline and fleet connection. Credentials use platform secure storage.

## Administrator and fleet settings

An administrator is a Laravel user created through the local command. Fleet settings hold the public hotline and default fare preset. Administrators may manage fleet data. Drivers may read settings and submit only their own trips.
