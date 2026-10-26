# NOVA System Architecture Specification

## 1. Architectural Philosophy

NOVA is engineered as a safety-critical, offline-first personal emergency response system. It operates reliably under adverse conditions:
- **Zero-Cloud Dependency**: Core fall detection, location analysis, contact management, and SMS dispatching execute entirely on-device.
- **Unidirectional Reactive Data Flow**: Managed via Flutter Provider (`AuthProvider`, `SafetyProvider`, `ThemeProvider`).
- **Resilient Fallbacks**: Multi-tier failovers for mapping (Google Maps -> OpenStreetMap -> Mathematical Radar Sweep), location (GPS -> Network -> Last Known -> Safe Default), and messaging (Direct SMS -> Native Intent -> Manual Copy).

---

## 2. Mermaid Architecture Diagram

```mermaid
graph TD
    subgraph UI_Layer ["Presentation & UI Layer"]
        DS[DashboardScreen]
        HV[HomeView - SOS & Map Radar]
        CV[ContactsView - Circle Management]
        AV[ActivityView - Security Timeline]
        SV[SettingsView - Preferences & Theme]
        FER[FallEventReviewScreen - Impact Analysis]
        AIM[AIMonitoringScreen - Data Science Lab]
    end

    subgraph State_Layer ["State Management (Provider)"]
        AP[AuthProvider]
        SP[SafetyProvider]
        TP[ThemeProvider]
    end

    subgraph Service_Layer ["Core Services Layer"]
        FS[FirestoreService - Local SharedPreferences DB]
        FDS[FallDetectionService]
        LS[LocationService - Geolocator]
        ILS[IdleLocationService]
        SMS[EmergencySmsService]
        NS[NotificationService]
        BS[BatteryService]
        DCS[DeviceContactsService]
        MFM[MLFallModel - Random Forest Engine]
        SAM[StationaryAnomalyModel]
        SFE[SensorFeatureExtractor]
        SHS[SmartwatchHealthService - Future Scope]
    end

    subgraph Native_Layer ["Native Android Integration"]
        MA[MainActivity.kt]
        NMS[NovaMonitoringService - Foreground Service]
        SC[com.nova.safety/sms Channel]
        NC[com.nova.safety/notifications Channel]
        Sensors[Hardware Accelerometer & Gyroscope]
        WakeLock[PowerManager Partial WakeLock]
        NotifMgr[Android NotificationManager]
    end

    %% Connections
    UI_Layer --> State_Layer
    State_Layer --> Service_Layer
    
    %% Fall Detection Pipeline
    Sensors --> NMS
    NMS --> NotifMgr
    Sensors --> FDS
    FDS --> SFE
    SFE --> MFM
    MFM --> SP
    
    %% Native Channels
    SMS --> SC
    SC --> MA
    NS --> NC
    NC --> MA
    NMS --> MA
    
    %% Persistence
    Service_Layer --> FS
    FS --> Disk[(Local Storage / SharedPreferences)]
```

---

## 3. Subsystem Breakdown

### 3.1 Presentation Layer (`lib/screens/`, `lib/widgets/`)
- `DashboardScreen`: Bottom navigation host with bottom bar indexing.
- `HomeView`: Central SOS trigger button, active incident status banner, map widget with dynamic switching (Google Maps vector, OpenStreetMap raster, and Radar fallback), and quick metrics.
- `ContactsView`: Emergency circle management with capacity limit (max 5), duplicate phone validation, and device contact picker.
- `ActivityView`: Real-time reactive chronological audit timeline of security events.
- `SettingsView`: Profile editing, monitoring toggle, theme toggle, and account session management.
- `AIMonitoringScreen` (Data Science Lab): Model evaluation artifact inspection, confusion matrix display, feature importance rankings, live synthetic fall testing, and Future Scope smartwatch notice.
- `FallEventReviewScreen`: Dedicated review screen triggered by notification taps or active alerts, displaying sensor impact g-force, timestamp, interactive mini-map, "I'm Okay" cancellation, and "Request Help" workflow.

### 3.2 State Management Layer (`lib/providers/`)
- `AuthProvider`: Handles authentication state, active user session, profile updates, and logout.
- `SafetyProvider`: Coordinates safety state machine:
  - Incident states: `NORMAL` -> `COUNTDOWN` -> `ACTIVE` -> `RESOLVED`.
  - Subscribes to `FallDetectionService`, `LocationService`, `IdleLocationService`, and `FirestoreService`.
- `ThemeProvider`: Manages `ThemeMode.light` vs `ThemeMode.dark` with persistence.

### 3.3 Services Layer (`lib/services/`)
- `FirestoreService`: Offline persistent database layer using `SharedPreferences` with per-user data partitions.
- `MLFallModel`: Pure-Dart inference engine loading 50 decision trees from `assets/ml/fall_detection_model.json`.
- `SensorFeatureExtractor`: Computes 10 spatiotemporal features from accelerometer and gyroscope streams.
- `StationaryAnomalyModel`: Calculates anomaly probability based on stationary session duration, time of day, and historical movement patterns.
- `EmergencySmsService`: Formats emergency text with GPS coordinates and triggers native SMS dispatching or native Messages composer.
- `NotificationService`: Manages native Android notification channels and alert notifications.

### 3.4 Native Android Layer (`android/app/src/main/kotlin/`)
- `MainActivity.kt`:
  - `com.nova.safety/sms`: Direct SMS sending via `SmsManager` and fallback intent via `Intent.ACTION_SENDTO` (`smsto:`).
  - `com.nova.safety/notifications`: Creates `nova_alerts` (high importance) and `nova_monitoring` (low importance) notification channels.
  - Deep-link intent handling (`com.nova.safety.ACTION_REVIEW_FALL`) for background notification taps.
- `NovaMonitoringService.kt`:
  - Dedicated Android Foreground Service with `ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE` and `FOREGROUND_SERVICE_TYPE_LOCATION`.
  - Acquires `PARTIAL_WAKE_LOCK` for sensor monitoring when screen is locked.
  - Hardware listener for `Sensor.TYPE_ACCELEROMETER` and `Sensor.TYPE_GYROSCOPE`.
  - Implements two-stage impact detection (free-fall candidate <0.6G followed by impact peak >3.2G within 1.5s).
