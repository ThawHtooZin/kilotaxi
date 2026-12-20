# Implementation Plan — Kilo Taxi Operations

**Feature** [Specification](spec.md)  
**Date** 2026-12-20  
**Status** Implemented; device checks pending

## Summary

Build a React administration dashboard, a Laravel API and a Flutter phone app. The driver meter stores trips locally and works offline. Paired drivers can submit completed totals to the fleet. The passenger screen shows the taxi hotline.

## Technical Context

- Web uses React, Vite and Tailwind CSS. Use the Dhamma School reference for a dark navigation sidebar, muted paper background, green accents and compact tables.
- API uses the existing Laravel 13 application, Sanctum and SQLite. Admin credentials are created locally through an Artisan command. Driver device credentials are issued by an authenticated admin.
- Mobile uses Flutter for Android and iOS, SQLite for local records, geolocator for location, flutter_map with OpenStreetMap for map display, and a Bluetooth Low Energy client for compatible printers.
- Mobile retains its active trip and history locally. Only completed trip totals and pricing snapshots are sent to the API. Coordinates stay on the phone.
- Use the device time for local history and Asia/Yangon for fleet reporting. Store timestamps in UTC.
- Platform location permissions, background execution limits and printer protocols depend on the device. Map tiles require network access and attribution.

## Constitution Check

The installed constitution is an unfilled template. The agreed scope and constraints are recorded in the feature specification and the decisions in research.md.

## Project Structure

    api/
      app/Console/Commands/
      app/Http/Controllers/
      app/Http/Middleware/
      app/Models/
      database/migrations/
      routes/api.php
    web/
      src/components/
      src/pages/
      src/lib/
      src/App.jsx
      src/index.css
    mobile/
      lib/
        data/
        meter/
        services/
        screens/
      android/
      ios/
    specs/001-taxi-operations/
      spec.md
      plan.md
      research.md
      data-model.md
      contracts/api.md
      quickstart.md
      tasks.md

## Design Decisions

Keep fare arithmetic in a Dart service independent of widgets. Save active state as it changes and restore it paused after an unexpected exit. Use stable client trip identifiers for repeatable submissions. Protect admin and driver endpoints with separate token abilities and check the authenticated model type.

## Constitution Check After Design

The design follows the specified project structure and keeps the meter available without the fleet service. No additional constitution rules have been adopted.

## Complexity Tracking

The API and local storage serve distinct needs. The mobile app remains functional during network outages and submits completed totals when pairing is available.
