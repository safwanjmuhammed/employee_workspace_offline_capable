# ShiftSync

**ShiftSync** is an offline-first, geofenced attendance tracker built with Flutter, Riverpod, Dio, and SQLite. It demonstrates production mobile architecture patterns—local SQLite single source of truth, the transactional outbox pattern, FIFO synchronization, and idempotent retry handling—inside a minimal Light & Dark Material 3 interface.

---

## Key Highlights

- **Offline-First Single Source of Truth (SSOT):** Read-through SQLite caching (`cache_kv`) paired with a persistent attendance queue (`attendance_outbox`) ensures instant warm startups and uninterrupted check-in/check-out when offline.
- **Transactional Outbox & Strict FIFO Sync:** Every attendance tap is written to SQLite first and drained in strict `seq ASC` order by a single-flight `SyncEngine`. Transient errors (offline, timeout, 5xx) halt the queue so a check-out can never overtake a check-in.
- **End-to-End Idempotency:** Each check-in/check-out generates a UUID v4 `eventId` at tap time and sends it as both payload field and `Idempotency-Key` header across retries. Server timeouts after commit safely replay `200 OK` without creating duplicate records.
- **Geofenced Check-In & Company Timezone:** Verifies proximity within the configured office radius using the Haversine formula and resolves workday boundaries (`yyyy-MM-dd`) in the organization's IANA timezone (`COMPANY_TZ`) rather than device local time.
- **Clean Architecture & Atomic Design System:** Strict layer boundaries (`core` → zero feature imports; `domain` → zero data/UI imports), a `ThemeExtension<AppColorTokens>` abstraction with persistent Light & Dark mode toggle, and reusable `common/{atom, molecule, organism}` components.
- **Zero-Install Reference Backend:** Includes a stateful pure-Dart REST server (`server/bin/server.dart`) implementing real `Idempotency-Key` replay (`200`), conflict detection (`409`), and validation (`422`).

---

## Architecture Overview

```mermaid
flowchart LR
  UI["Presentation\n(Screens & Atomic Widgets)"] --> State["Riverpod Controllers\n(DashboardState, ThemeMode)"]
  State --> Domain["Domain\n(Models, Pure Rules, Use Cases, Repo Contracts)"]
  Data["Data\n(SQLite Cache/Outbox, Dio Remote, Repo Impls)"] --> Domain
  Domain --> Core["Core\n(SyncEngine, Clock, Geo, Location, Connectivity, Theme)"]
  Data --> Core
```

```text
lib/
  main.dart                                # Timezone + SQLite bootstrap, ProviderScope overrides
  src/
    app.dart                               # ShiftSyncApp (Light & Dark Material 3 themes)
    config/app_config.dart                 # --dart-define configuration
    core/
      clock/company_clock.dart             # Injectable IANA company-timezone clock
      db/app_database.dart                 # SQLite schema (cache_kv + attendance_outbox)
      di/core_providers.dart               # Infrastructure Riverpod providers
      dio_api_service/                     # Dio client, IApiService, interceptor, ApiException
      location/                            # Haversine math & GeolocatorLocationService
      network/connectivity_service.dart    # Reactive connectivity_plus wrapper
      sync/sync_engine.dart                # Generic single-flight FIFO SyncEngine<T>
      theme/                               # AppColorTokens (ThemeExtension), AppTheme, ThemeModeController
      utils/date_time_formatter.dart       # Centralized timezone-aware formatting
    common/
      atom/                                # AppCard, StatusChip, ElapsedTimerText
      molecule/                            # MetricTile, StatCard, SyncStatusBar
      organism/                            # TodayAttendanceCard, AttendanceRecordTile
    feature/
      attendance/
        domain/                            # Models, AttendanceRepository, AttendanceRules, AttendanceService
        data/                              # OutboxStore, AttendanceRemoteDataSource, AttendanceRepositoryImpl
        presentation/                      # AttendanceProviders, AttendanceHistoryScreen
      dashboard/
        domain/                            # Employee, OfficeConfig, DashboardSnapshot, DashboardRepository
        data/                              # CacheStore, DashboardRemoteDataSource, DashboardRepositoryImpl
        presentation/                      # DashboardController & DashboardState, DashboardScreen, HomeShell
server/
  bin/server.dart                          # Zero-dependency stateful Dart reference API
```

For a deeper technical breakdown of the outbox protocol, idempotency guarantees, and Clean Architecture boundaries, see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

---

## Quick Start

### 1. Start the Reference Backend
Requires only the Dart SDK bundled with Flutter:
```bash
dart run server/bin/server.dart
```
The server listens on `http://localhost:8080` and exposes:
- `GET /health`
- `GET /employee/me`
- `GET /attendance?month=YYYY-MM`
- `POST /attendance/events` *(supports `Idempotency-Key` replay, `409` duplicate conflict, `422` ordering checks)*

### 2. Configure Environment
Copy `.env.example.json` to `.env.json` (git-ignored) and set `API_BASE_URL` for your target device:
```bash
cp .env.example.json .env.json
```
- **Android Emulator:** `http://10.0.2.2:8080` *(default)*
- **iOS Simulator:** `http://127.0.0.1:8080`
- **Physical Device (USB):** run `adb reverse tcp:8080 tcp:8080` and use `http://127.0.0.1:8080`

### 3. Run & Test
```bash
flutter pub get
flutter analyze
flutter test
flutter run --dart-define-from-file=.env.json
```

---

## Automated Test Suite

| Test File | Coverage |
|---|---|
| `test/attendance_rules_test.dart` | Daily check-in/check-out state machine, 200 m geofence validation, outbox merge reconciliation, and offline shift statistics |
| `test/attendance_idempotency_test.dart` | Duplicate tap guard and server commit-then-timeout recovery via `Idempotency-Key` replay without duplicate server records |
| `test/outbox_persistence_test.dart` | Real SQLite file close/reopen persistence, strict `seq ASC` sync order, `409` conflict rejection, and transient `500` queue halt |
| `test/theme_persistence_test.dart` | `ThemeModeController` Light/Dark toggling and persistence across SQLite restarts |
| `test/dashboard_widget_test.dart` | Loading view, offline + `Pending Sync` indicators, Light/Dark AppBar toggle, and zero layout exceptions |

---

## Tech Stack

- **Flutter & Dart** (null safety, Material 3)
- **Riverpod** (`flutter_riverpod`) for dependency injection and reactive state
- **sqflite** (+ `sqflite_common_ffi` for deterministic disk-backed tests)
- **Dio** for HTTP transport, timeouts, and normalized error mapping
- **Geolocator** & **connectivity_plus** behind clean testable interfaces
- **timezone** & **intl** for company-timezone workday calculation
