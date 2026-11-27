# ShiftSync Architecture

This document explains the architectural principles, data flow, synchronization protocol, and design-system structure used in **ShiftSync**.

---

## 1. Clean Architecture & SOLID Boundaries

ShiftSync follows a **feature-first Clean Architecture** layout with strict unidirectional dependencies:

- **`core/`** owns cross-cutting abstractions (`CompanyClock`, `LocationService`, `ConnectivityService`, `SyncEngine<T>`, `IApiService`, `AppDatabase`, `AppTheme`) and imports **nothing** from `feature/`.
- **`feature/*/domain/`** owns entities, pure business rules (`AttendanceRules`), repository contracts (`AttendanceRepository`, `DashboardRepository`), and application use cases (`AttendanceService`). It imports **nothing** from `data/`, `presentation/`, `dio`, or `sqflite`.
- **`feature/*/data/`** implements domain and `core/sync/` contracts using `sqflite` (`CacheStore`, `OutboxStore`) and `IApiService` (`AttendanceRemoteDataSource`, `DashboardRemoteDataSource`).
- **`feature/*/presentation/`** binds domain services and repositories via Riverpod providers and renders minimal widgets composed from `common/{atom, molecule, organism}`.

### SOLID Highlights
- **Single Responsibility:** Providers are split by layer (`core_providers.dart`, `attendance_providers.dart`, `dashboard_providers.dart`), date formatting is centralized in `DateTimeFormatter`, and the 1-second shift timer is isolated inside `ElapsedTimerText` so dashboard cards never rebuild every second.
- **Dependency Inversion:** `SyncEngine<T extends SyncableEvent>` depends on generic `SyncOutbox<T>` and `SyncTransport<T>` interfaces; `ThemeModeController` depends on `ThemePreferenceStore`.
- **Open/Closed:** New syncable event types can reuse `SyncEngine<T>` without modifying core synchronization code.

---

## 2. Offline-First Single Source of Truth (SQLite)

SQLite (`shiftsync.db`) contains two tables:

| Table | Role | Key Invariants |
|---|---|---|
| `cache_kv` | Read-through JSON cache (`employee_me`, `attendance_history`) and local preferences (`pref_theme_mode`) | Stores `updated_at_utc` for offline freshness indicators; overwritten atomically via `ConflictAlgorithm.replace`. |
| `attendance_outbox` | Ordered write-ahead queue for check-in and check-out events | `seq INTEGER PRIMARY KEY AUTOINCREMENT` enforces FIFO order; `event_id TEXT UNIQUE` enforces idempotent identity; partial index `UNIQUE(work_date, type) WHERE sync_status != 'rejected'` blocks duplicate active taps at the database level. |

### Read Flow (Stale-While-Revalidate)
1. On startup, `DashboardController.build()` reads `DashboardRepository.loadCachedSnapshot()`.
2. If cached data exists, the UI renders immediately with zero network wait while a background sync + refresh runs.
3. `DashboardRepositoryImpl.refreshFromRemote()` writes fetched JSON into `cache_kv` and reconstructs the emitted `DashboardSnapshot` via `loadCachedSnapshot()`, keeping SQLite as the single read path.
4. `AttendanceRules.mergeHistoryWithOutbox()` overlays non-rejected outbox events (`seq ASC`) onto cached server records so pending and recently synced actions appear immediately.

### Reactive Connectivity Handling
`DashboardController` subscribes to `ConnectivityService.onOnlineChanged`:
- Transitioning **offline** immediately reloads the SQLite snapshot with `isOffline: true` so the status pill and banner update live.
- Transitioning **online** automatically triggers `syncNow()`, draining the outbox and refreshing cached data.

---

## 3. Transactional Outbox & Idempotency Protocol

Every valid attendance tap—whether online or offline—executes one unified write path:

1. `AttendanceService.performAction()` validates the daily state machine (`AttendanceRules.validateAction`), acquires a GPS fix (`LocationService`), and checks the Haversine distance against the cached office geofence (`AttendanceRules.validateGeofence`).
2. A client UUID v4 `eventId` is generated **once at tap time** and persisted into `attendance_outbox` with `sync_status = 'pending'`.
3. `SyncEngine.syncPending()` acquires an in-memory single-flight lock (`_inFlight`) and processes pending rows strictly in `seq ASC` order:
   - **`200` / `201`:** Marks the row `synced`.
   - **`409` / `422`:** Marks the row `rejected` with the server reason and continues.
   - **Offline / Timeout / `5xx`:** Increments `attempts`, records `last_error`, and **stops immediately** so a `check_out` can never overtake an unsynced `check_in`.

### Timeout-After-Commit Recovery
If the server commits a `POST /attendance/events` request but the HTTP response times out before reaching the client, the event remains `pending`. On the next sync pass, `SyncEngine` retries with the exact same `Idempotency-Key` (`eventId`). The server recognizes the key in its idempotency store and responds `200 {"replayed": true}` without inserting a duplicate row.

---

## 4. State Management & Design System

### Riverpod State Shape
`DashboardController extends AsyncNotifier<DashboardState>` exposes a single immutable `DashboardState`:
- `snapshot`: SQLite-derived `DashboardSnapshot`
- `isSyncing`: drives AppBar and banner sync indicators reactively
- `isRecordingAttendance`: disables check-in/check-out CTA while GPS + persistence run

### Theme Abstraction (`ThemeExtension`)
- `AppColorTokens extends ThemeExtension<AppColorTokens>` defines semantic tokens (`surface`, `surfaceSubtle`, `border`, `textPrimary`, `textSecondary`, `accent`, `success`, `warning`, `danger`, `neutral`) for both Light and Dark themes.
- Widgets access colors strictly via `context.colors` without hardcoded hex literals.
- `ThemeModeController` toggles Light/Dark mode and persists the selection via `ThemePreferenceStore` (`SqliteThemePreferenceStore`).

### Atomic Component Hierarchy (`lib/src/common/`)
- **Atoms:** `AppCard`, `StatusChip`, `ElapsedTimerText`
- **Molecules:** `MetricTile`, `StatCard`, `SyncStatusBar`
- **Organisms:** `TodayAttendanceCard`, `AttendanceRecordTile`
