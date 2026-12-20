# Kilo Taxi — Software Feature Specification

Version: 1.0 (MVP)  
Platforms: Android and iOS  
Target user: Taxi drivers  
Product: Offline first GPS taxi meter

Source: [Shared planning chat](https://chatgpt.com/share/6b27b8d0-471c-83ec-8187-0bb150ac3a23). This is the proposed product scope, not a verified inventory of another app's internals.

The later [operations specification](specs/001-taxi-operations/spec.md) extends this meter scope with a React admin dashboard, Laravel fleet API, optional trip submission and a passenger hotline screen. Its scope supersedes the exclusions in section 6 below.

## 1. Application structure

```text
Kilo Taxi
├── Meter (Home)
│   ├── Idle Meter
│   ├── Active Trip
│   └── Trip Summary
├── Trip History
│   └── Trip Details
├── Earnings
├── Settings
│   ├── Fare Configuration
│   ├── Driver Profile
│   ├── Vehicle Information
│   ├── Receipt & Printer
│   └── Application Preferences
└── Help & About
```

Main navigation tabs: **Meter**, **History**, **Earnings**, **Settings**. Help & About is a secondary destination.

## 2. Functional specifications

### Taxi Meter

Category: Trip Management · Page: Home / Meter

| ID | Feature | Description |
| --- | --- | --- |
| M01 | Start Trip | Start GPS tracking and fare calculation. |
| M02 | Live Fare | Display the current payable amount in MMK. |
| M03 | Distance | Display total distance traveled in kilometers. |
| M04 | Trip Duration | Display elapsed journey time. |
| M05 | Waiting Time | Automatically detect and calculate waiting time. |
| M06 | Current Speed | Display vehicle speed in km/h. |
| M07 | GPS Status | Display GPS availability and accuracy. |
| M08 | Pause / Resume | Suspend and resume meter calculation. |
| M09 | Additional Charges | Manually add extra charges. |
| M10 | Finish Trip | Stop tracking and finalize the fare. |
| M11 | Cancel Trip | Discard the current trip after confirmation. |

### Trip Summary

Category: Trip Management · Page: Trip Summary

| ID | Feature | Description |
| --- | --- | --- |
| TS01 | Journey Information | Display start and end times, distance and duration. |
| TS02 | Fare Breakdown | Display base fare, distance charges, waiting charges and extras. |
| TS03 | Total Fare | Display the final payable amount. |
| TS04 | Journey Route | Display the recorded route on a map when available. |
| TS05 | Save Trip | Store the completed trip locally. |
| TS06 | Share Receipt | Generate and share a digital receipt. |
| TS07 | Print Receipt | Print through a compatible Bluetooth printer. |

### Trip History

Category: Records Management · Pages: Trip History, Trip Details

| ID | Feature | Description |
| --- | --- | --- |
| TH01 | Trip List | Display previously completed trips. |
| TH02 | Date Filter | Filter trips by date or date range. |
| TH03 | Trip Details | View complete journey and fare information. |
| TH04 | Delete Trip | Remove a saved trip after confirmation. |
| TH05 | Receipt | View, share or reprint previous receipts. |

### Earnings

Category: Reporting · Page: Earnings Dashboard

| ID | Feature | Description |
| --- | --- | --- |
| E01 | Daily Earnings | Display today's total revenue. |
| E02 | Weekly Earnings | Display weekly revenue. |
| E03 | Monthly Earnings | Display monthly revenue. |
| E04 | Custom Period | Display revenue for a selected date range. |
| E05 | Trip Statistics | Display total trips, distance and duration. |
| E06 | Earnings Chart | Visualize revenue over time. |

### Fare Configuration

Category: Settings · Page: Fare Configuration

| ID | Feature | Description |
| --- | --- | --- |
| F01 | Base Fare | Set the initial charge when starting a trip. |
| F02 | Base Distance | Set the distance included in the base fare. |
| F03 | Distance Rate | Set the charge per additional kilometer. |
| F04 | Waiting Rate | Set the charge per minute of waiting. |
| F05 | Minimum Fare | Set the minimum payable amount per trip. |
| F06 | Waiting Threshold | Set the speed threshold used to detect waiting. |
| F07 | Fare Rounding | Round the final fare to a configured increment. |
| F08 | Fare Presets | Save and switch between pricing configurations. |

### Driver & Vehicle

Category: Settings · Pages: Driver Profile, Vehicle Information

| ID | Feature | Description |
| --- | --- | --- |
| D01 | Driver Profile | Store the driver name and phone number. |
| D02 | Vehicle Information | Store the vehicle model and registration number. |
| D03 | Taxi Group | Store the taxi organization name and logo. |

### Receipt & Printer

Category: Settings · Page: Receipt & Printer

| ID | Feature | Description |
| --- | --- | --- |
| R01 | Printer Connection | Connect to a compatible Bluetooth printer. |
| R02 | Test Print | Verify printer functionality. |
| R03 | Receipt Configuration | Configure the receipt header and footer. |
| R04 | Receipt Preview | Preview the receipt before printing. |

### Application Preferences

Category: Settings · Page: Application Preferences

| ID | Feature | Description |
| --- | --- | --- |
| S01 | Language | Select Myanmar or English. |
| S02 | Appearance | Select light or dark mode. |
| S03 | Screen Wake Lock | Keep the screen active during trips. |
| S04 | Sound | Enable or disable meter sounds. |
| S05 | Data Backup | Export and restore application records. |

### Help & About

Category: Support · Page: Help & About

| ID | Feature | Description |
| --- | --- | --- |
| H01 | User Guide | Explain how to operate the meter. |
| H02 | Contact Support | Display developer contact information. |
| H03 | About | Display the app version and company information. |
| H04 | Legal | Provide the privacy policy and terms of service. |

## 3. Maps

| Page | Map functionality |
| --- | --- |
| Meter | Show live vehicle location and the traveled route during an active trip. |
| Trip Summary | Show the completed route with pickup and drop-off markers. |
| Trip Details | Show the historical route from saved GPS coordinates. |

Use `flutter_map` with OpenStreetMap tiles. Support live location, camera following, route polylines, pickup and drop-off markers, zoom, recenter and fullscreen views. GPS tracking and fare calculation must continue without internet even when map tiles cannot load. Navigation, destination search and route planning are outside the MVP.

## 4. Core system requirements

| ID | Requirement |
| --- | --- |
| SYS01 | Offline meter functionality. |
| SYS02 | Background GPS tracking. |
| SYS03 | Filter GPS noise and inaccurate coordinates. |
| SYS04 | Automatically recover active trips after crashes. |
| SYS05 | Persist records in a local database. |
| SYS06 | Use battery efficient location tracking. |
| SYS07 | Prevent duplicate active trips. |
| SYS08 | Preserve the original fare configuration for historical trips. |
| SYS09 | Manage location and Bluetooth permissions. |
| SYS10 | Keep fare calculation independent of UI rendering. |

## 5. Data entities

| Entity | Purpose |
| --- | --- |
| Driver | Driver information. |
| Vehicle | Vehicle information. |
| Trip | Journey records. |
| TripLocation | Recorded GPS coordinates. |
| FareConfiguration | Pricing rules. |
| AdditionalCharge | Extra journey charges. |
| AppSettings | Application preferences. |

## 6. Scope and architecture

The MVP is a standalone mobile meter. Use Flutter for Android and iOS, geolocation plus native background services for tracking, and SQLite for local records. The React web and Laravel API projects are prepared as shells for future work; the meter does not depend on them.

Out of scope for V1: passenger app, ride booking, driver dispatch, online payments, authentication and registration, cloud synchronization, centralized admin dashboard and subscriptions.

The precise fare calculation rules and any applicable Myanmar taxi meter requirements still need to be established before implementing fares.
