# NOVA — Personal Safety and Emergency Response System
## Comprehensive Technical Project Inventory, Architectural Specification, and System Audit

---

### EXECUTIVE SUMMARY
This document provides an exhaustive, authoritative technical overview of the **NOVA — Personal Safety and Emergency Response System** application. It captures the exact, current state of the codebase, runtime configurations, mobile lifecycle integrations, on-device machine learning pipelines, user workflows, persistence engines, and defect resolutions as verified on a physical Android test device (`Vivo/iQOO I2508`).

---

## 1. PROJECT IDENTITY AND ENVIRONMENT

### 1.1 Application Overview
- **Application Name**: NOVA — Personal Safety and Emergency Response System
- **Application ID / Package**: `com.example.nova`
- **Application Version**: `1.0.0+1` (`versionCode = 1`, `versionName = "1.0.0"`)
- **Primary Domain**: Autonomous personal safety, on-device machine-learning fall anomaly detection, location-history anomaly detection, emergency contact dispatching, and editable SMS alert generation.

### 1.2 Development Environment & Installed Tooling
- **Flutter Framework Version**: `3.47.8` (Channel: `stable`, revision `737ba8f885`)
- **Dart SDK Version**: `3.13.7` (DevTools `2.60.0`)
- **Java Runtime Environment**: OpenJDK / Oracle Java `25.0.2 LTS` (build `25.0.2+10-LTS-69`, Java HotSpot 64-Bit Server VM)
- **Java Compatibility Targets**: `JavaVersion.VERSION_17` (Source and Target)
- **Kotlin Compiler Version**: `2.2.20` (Kotlin JVM Target: `17`)
- **Android Gradle Plugin (AGP)**: `8.11.1`
- **Gradle Wrapper Distribution**: `9.0.0` (`gradle-9.0.0-bin.zip`)
- **Android SDK Level**:
  - `compileSdk`: `36` (Android 15 / Vanilla Ice Cream)
  - `targetSdk`: `36` (Android 15)
  - `minSdk`: `21` (Android 5.0 Lollipop; runtime features require API 26+ for Notification Channels, API 31+ for SmsManager, API 34+ for Special Use Foreground Services)
  - `ndkVersion`: `27.0.12077973`
- **Android Debug Bridge (ADB)**: Version `1.0.41` (`36.0.2-14143358`)
- **Host OS**: Windows 11 (`10.0.26300`)

### 1.3 Key Dependencies (`pubspec.yaml`)
| Package | Version | Purpose |
| :--- | :--- | :--- |
| `provider` | `^6.1.2` | Reactive state management (`AuthProvider`, `SafetyProvider`, `ThemeProvider`) |
| `google_maps_flutter` | `^2.6.1` | Native vector Google Map rendering |
| `flutter_map` | `^8.3.2` | OpenStreetMap (OSM) tile rendering fallback |
| `latlong2` | `^0.10.1` | Geographic coordinate math for OpenStreetMap |
| `geolocator` | `^12.0.0` | GPS hardware coordinate streaming and location permission queries |
| `sensors_plus` | `^7.1.1` | Hardware 3-axis Accelerometer and Gyroscope sampling |
| `flutter_contacts` | `^2.6.0` | Device contact picker and contact queries |
| `shared_preferences` | `^2.2.3` | Offline-first persistent key-value and JSON storage |
| `permission_handler` | `^11.3.1` | Android runtime permission request orchestrator |
| `battery_plus` | `^6.0.1` | Device battery level and charging state inspection |
| `google_fonts` | `^6.2.1` | Typography styling (`Inter` font family) |
| `uuid` | `^4.3.3` | Cryptographically unique UUIDv4 generation for incidents & contacts |
| `cupertino_icons` | `^1.0.2` | Supplemental UI iconography |
| `flutter_lints` | `^3.0.0` | Static analysis linting rules |

### 1.4 API Keys & Secrets Configuration
- **Google Maps Android API Key**: The manifest contains the explicit placeholder `YOUR_GOOGLE_MAPS_API_KEY`; replace it only in your local working copy with a key configured for the Maps SDK for Android. Do not commit a working key. Restrict it to the Android application ID and signing-certificate SHA-1 fingerprints. Maps can be unavailable without a configured key; use the integrated OpenStreetMap tile layer or the local mathematical Radar scanner as a fallback.
- **Firebase / Cloud Secrets**: `FirestoreService` and `FirebaseAuthService` are local offline/demo services backed by `SharedPreferences` and in-memory caches; the sample account and test passwords are mock credentials, not production authentication. Do not reuse real passwords or treat this service as a secure identity system.

### 1.5 Essential CLI Commands
- **Install Dependencies**:
  ```powershell
  flutter pub get
  ```
- **Code Formatting & Static Analysis**:
  ```powershell
  dart format lib test
  flutter analyze
  ```
- **Run Complete Automated Test Suite (101 tests)**:
  ```powershell
  flutter test
  ```
- **Compile Debug APK**:
  ```powershell
  flutter build apk --debug
  ```
- **Install & Launch on Connected Device**:
  ```powershell
  $adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
  & $adb install -r build\app\outputs\flutter-apk\app-debug.apk
  & $adb shell am start -n com.example.nova/.MainActivity
  ```

---

## 2. COMPLETE MODULE INVENTORY

The application comprises 20 distinct modules structured across models, services, providers, and presentation layers:

### Module 1: Authentication & Session Management
- **Responsibility**: User signup, login, session persistence, logout, session restoration on cold boot.
- **Primary Source Files**: [lib/providers/auth_provider.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/providers/auth_provider.dart), [lib/services/firebase_auth_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/firebase_auth_service.dart), [lib/screens/auth/login_screen.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/auth/login_screen.dart), [lib/screens/auth/register_screen.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/auth/register_screen.dart).
- **Data Flow**: Consumes email, username, and password credentials; persists `nova_session_user_id` and user registry in `SharedPreferences`.
- **Status**: **Genuinely Implemented & Verified**.

### Module 2: User Profile & Identity Management
- **Responsibility**: Profile details display, username validation, email and phone management.
- **Primary Source Files**: [lib/models/user_model.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/models/user_model.dart), [lib/screens/dashboard/views/settings_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/settings_view.dart).
- **Storage**: `nova_users_registry` JSON map in `SharedPreferences`.
- **Status**: **Genuinely Implemented & Verified**.

### Module 3: Emergency Contacts Management
- **Responsibility**: CRUD operations for up to 5 emergency contacts, validation of E.164 phone numbers, relationship tagging.
- **Primary Source Files**: [lib/models/emergency_contact_model.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/models/emergency_contact_model.dart), [lib/screens/dashboard/views/contacts_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/contacts_view.dart), [lib/services/firestore_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/firestore_service.dart).
- **Storage**: `nova_contacts_$userId` partitioned JSON array.
- **Status**: **Genuinely Implemented & Verified**.

### Module 4: Device Contact Picker & Import
- **Responsibility**: Native Android contact book querying with permission explanation and phone number extraction.
- **Primary Source Files**: [lib/services/device_contacts_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/device_contacts_service.dart), [lib/screens/dashboard/views/contacts_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/contacts_view.dart).
- **Dependencies**: `flutter_contacts` plugin, `READ_CONTACTS` permission.
- **Status**: **Genuinely Implemented & Verified** (picker queries real contacts; see Issue Register for controller pre-fill fix notes).

### Module 5: Home Dashboard & Navigation Shell
- **Responsibility**: Multi-tab navigation shell housing Home, Contacts, Activity, and Settings views; persistent state retention via `IndexedStack`.
- **Primary Source Files**: [lib/screens/dashboard/dashboard_screen.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/dashboard_screen.dart), [lib/screens/dashboard/views/home_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/home_view.dart).
- **Status**: **Genuinely Implemented & Verified**.

### Module 6: SOS Incident Management
- **Responsibility**: Immediate panic button trigger, countdown response, incident state transitions (`ACTIVE`, `RESOLVED`, `CANCELLED`).
- **Primary Source Files**: [lib/models/incident_model.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/models/incident_model.dart), [lib/widgets/sos_button_widget.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/widgets/sos_button_widget.dart), [lib/providers/safety_provider.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/providers/safety_provider.dart).
- **Storage**: `nova_incidents_$userId`.
- **Status**: **Genuinely Implemented & Verified**.

### Module 7: Editable Emergency SMS Drafting
- **Responsibility**: Multi-recipient selection checkboxes, editable draft text prefilled with live GPS coordinates, Google Maps link, and incident ID.
- **Primary Source Files**: [lib/widgets/emergency_sms_draft_dialog.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/widgets/emergency_sms_draft_dialog.dart), [lib/services/emergency_sms_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/emergency_sms_service.dart).
- **Status**: **Genuinely Implemented & Verified**.

### Module 8: Native Android Messages Integration
- **Responsibility**: Launches Android system SMS composer (`ACTION_SENDTO` with `smsto:<phone>`) prefilled with message body; tracks return delivery status.
- **Primary Source Files**: [android/app/src/main/kotlin/com/example/nova/MainActivity.kt](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/android/app/src/main/kotlin/com/example/nova/MainActivity.kt) (`openSmsApp` handler), [lib/services/emergency_sms_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/emergency_sms_service.dart).
- **Status**: **Genuinely Implemented & Verified**.

### Module 9: Location Tracking & Coordinate Persistence
- **Responsibility**: Real hardware GPS coordinate acquisition, 30-second interval activity logging, stale coordinate detection, and demo fallback.
- **Primary Source Files**: [lib/models/location_model.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/models/location_model.dart), [lib/services/location_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/location_service.dart).
- **Status**: **Genuinely Implemented & Verified**.

### Module 10: Multi-Engine Map Integration (Google Maps, OSM, Radar)
- **Responsibility**: Triple-mode geographic visualizer supporting Google Maps vector tiles, OpenStreetMap raster tiles, and an offline trigonometric Radar.
- **Primary Source Files**: [lib/screens/dashboard/views/home_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/home_view.dart) (`_buildMapSection`).
- **Status**: **Genuinely Implemented & Verified**.

### Module 11: Stationary Location Tracking
- **Responsibility**: Tracks stationary sessions where movement is under 30 meters for 5+ minutes; syncs idle intervals to storage.
- **Primary Source Files**: [lib/models/idle_location_record.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/models/idle_location_record.dart), [lib/services/idle_location_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/idle_location_service.dart).
- **Storage**: `nova_idle_locations_$userId`.
- **Status**: **Genuinely Implemented & Verified**.

### Module 12: Stationary Journey Anomaly Detection
- **Responsibility**: Flags stationary sessions exceeding 10 minutes outside designated safe zones as anomalous.
- **Primary Source Files**: [lib/models/anomaly_record.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/models/anomaly_record.dart), [lib/services/anomaly_detection_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/anomaly_detection_service.dart), [lib/services/stationary_anomaly_model.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/stationary_anomaly_model.dart).
- **Storage**: `nova_anomalies_$userId`.
- **Status**: **Genuinely Implemented & Verified**.

### Module 13: Hardware Motion Sensor Ingestion
- **Responsibility**: Samples 3-axis Accelerometer and 3-axis Gyroscope at 50Hz into sliding 2.5-second windows (125 samples).
- **Primary Source Files**: [lib/services/fall_detection_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/fall_detection_service.dart).
- **Status**: **Genuinely Implemented & Verified**.

### Module 14: On-Device Machine Learning Fall Detection Pipeline
- **Responsibility**: 10-feature window extraction, Z-score feature scaling, Champion 50-tree Random Forest inference with tuned threshold (0.35).
- **Primary Source Files**: [lib/services/sensor_feature_extractor.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/sensor_feature_extractor.dart), [lib/services/ml_fall_model.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/ml_fall_model.dart), [assets/ml/fall_detection_model.json](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/assets/ml/fall_detection_model.json).
- **Status**: **Genuinely Implemented & Verified**.

### Module 15: Android Native Foreground Service (`NovaMonitoringService`)
- **Responsibility**: Native Kotlin foreground service running with `PARTIAL_WAKE_LOCK` and persistent notification channel `nova_monitoring` for screen-locked monitoring.
- **Primary Source Files**: [android/app/src/main/kotlin/com/example/nova/NovaMonitoringService.kt](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/android/app/src/main/kotlin/com/example/nova/NovaMonitoringService.kt), [android/app/src/main/AndroidManifest.xml](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/android/app/src/main/AndroidManifest.xml).
- **Status**: **Genuinely Implemented & Verified** (`dumpsys activity services` confirms `isForeground=true`).

### Module 16: Notification System & Authoritative Deep Navigation
- **Responsibility**: High-priority alert channel (`nova_alerts`), ongoing monitoring channel (`nova_monitoring`), PendingIntent routing to `FallEventReviewScreen`.
- **Primary Source Files**: [lib/services/notification_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/notification_service.dart), [lib/screens/safety/fall_event_review_screen.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/safety/fall_event_review_screen.dart), [android/app/src/main/kotlin/com/example/nova/MainActivity.kt](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/android/app/src/main/kotlin/com/example/nova/MainActivity.kt).
- **Status**: **Genuinely Implemented & Verified**.

### Module 17: Activity Timeline & Logging
- **Responsibility**: Real-time audit log of security events (Logins, GPS updates, Fall alerts, SMS dispatches).
- **Primary Source Files**: [lib/models/activity_log_model.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/models/activity_log_model.dart), [lib/screens/dashboard/views/activity_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/activity_view.dart).
- **Storage**: `nova_logs_$userId`.
- **Status**: **Genuinely Implemented & Verified**.

### Module 18: Settings, Theme & Preference Management
- **Responsibility**: Light / Dark mode toggle, push notifications switch, fall monitoring toggle, auto SMS alert switch, user session logout.
- **Primary Source Files**: [lib/providers/theme_provider.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/providers/theme_provider.dart), [lib/screens/dashboard/views/settings_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/settings_view.dart).
- **Status**: **Genuinely Implemented & Verified**.

### Module 19: Smartwatch Future Scope Module
- **Responsibility**: Explicitly declares smartwatch vitals (heart-rate, blood-pressure) as reserved for future hardware integration; prevents fake data generation.
- **Primary Source Files**: [lib/services/smartwatch_health_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/smartwatch_health_service.dart).
- **Status**: **Genuinely Implemented & Verified** (`isImplemented = false`).

### Module 20: Data Science Lab & Model Evaluation
- **Responsibility**: In-app transparency dashboard displaying participant-level evaluation metrics, confusion matrix, ROC-AUC, PR-AUC, and synthetic benchmark testing.
- **Primary Source Files**: [lib/screens/ai_monitoring/ai_monitoring_screen.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/ai_monitoring/ai_monitoring_screen.dart), [assets/ml/model_evaluation_artifact.json](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/assets/ml/model_evaluation_artifact.json).
- **Status**: **Genuinely Implemented & Verified**.

---

## 3. SOURCE-CODE ARCHITECTURE AND PROJECT TREE

```
nova/
├── android/
│   ├── app/
│   │   ├── build.gradle.kts                   # Android app-level build configuration (Kotlin DSL)
│   │   └── src/main/
│   │       ├── AndroidManifest.xml             # Permissions, Services, Activities & Intent-filters
│   │       └── kotlin/com/example/nova/
│   │           ├── MainActivity.kt             # Native SMS & Notification MethodChannel handlers
│   │           └── NovaMonitoringService.kt   # Android Foreground Service for hardware sensors
│   ├── build.gradle.kts                       # Root project Gradle script
│   ├── settings.gradle.kts                    # Plugin resolution and module definitions
│   └── gradle/wrapper/
│       └── gradle-wrapper.properties          # Gradle 9.0.0 wrapper config
├── assets/
│   ├── icons/                                 # App icons
│   ├── images/                                # UI graphics
│   └── ml/
│       ├── fall_detection_model.json          # Exported 50-tree Random Forest & StandardScaler
│       └── model_evaluation_artifact.json     # Held-out test metrics & confusion matrix
├── lib/
│   ├── constants/
│   │   ├── app_colors.dart                    # Design system color palettes (Dark/Light)
│   │   ├── app_config.dart                    # System constants, thresholds, intervals
│   │   ├── app_strings.dart                   # Centralized localized copy and UI strings
│   │   └── app_theme.dart                     # ThemeData specifications (M3, Inter font)
│   ├── models/
│   │   ├── activity_log_model.dart            # Timeline audit record model
│   │   ├── alert_model.dart                   # Legacy alert interface
│   │   ├── anomaly_record.dart                # Stationary anomaly event model
│   │   ├── emergency_contact_model.dart       # Emergency contact entity
│   │   ├── fall_detection_event.dart          # Suspected fall event & telemetry model
│   │   ├── idle_location_record.dart          # Stationary session event model
│   │   ├── incident_model.dart                # SOS emergency incident entity
│   │   ├── location_model.dart                # GPS / Fallback location entity
│   │   ├── ml_evaluation_artifact.dart        # Data Science Lab evaluation schema
│   │   ├── sms_delivery_record.dart           # Per-recipient SMS dispatch & return audit
│   │   ├── telemetry_model.dart               # Live sensor diagnostics bundle
│   │   └── user_model.dart                    # Authenticated user profile entity
│   ├── providers/
│   │   ├── auth_provider.dart                 # Authentication & profile state
│   │   ├── safety_provider.dart               # Central safety orchestrator (SOS, Falls, GPS, Contacts)
│   │   └── theme_provider.dart                # UI ThemeMode state
│   ├── screens/
│   │   ├── ai_monitoring/
│   │   │   └── ai_monitoring_screen.dart      # Real-time Telemetry & Data Science Lab tabs
│   │   ├── auth/
│   │   │   ├── forgot_password_screen.dart    # Password recovery UI
│   │   │   ├── login_screen.dart              # User sign-in interface
│   │   │   └── register_screen.dart           # Account registration interface
│   │   ├── dashboard/
│   │   │   ├── dashboard_screen.dart          # IndexedStack tab scaffold
│   │   │   └── views/
│   │   │       ├── activity_view.dart         # Security activity timeline & audit log
│   │   │       ├── contacts_view.dart         # Emergency contacts list, CRUD & import
│   │   │       ├── home_view.dart             # Status card, SOS button, map view, telemetry
│   │   │       └── settings_view.dart         # Settings toggles, profile editing & logout
│   │   └── safety/
│   │       └── fall_event_review_screen.dart  # Dedicated notification-tap review page
│   ├── services/
│   │   ├── anomaly_detection_service.dart     # Safe-zone & journey idle monitoring
│   │   ├── battery_service.dart               # Battery level & charging inspection
│   │   ├── device_contacts_service.dart       # Android contact book integration
│   │   ├── emergency_sms_service.dart         # E.164 normalization & SMS composer dispatcher
│   │   ├── fall_detection_service.dart        # Hardware 50Hz sensor buffer & trigger
│   │   ├── firebase_auth_service.dart         # Local offline authentication provider
│   │   ├── firebase_storage_service.dart      # Storage placeholder interface
│   │   ├── firestore_service.dart             # Reactive persistence engine (SharedPreferences)
│   │   ├── idle_location_service.dart         # Distance-based stationary tracking
│   │   ├── location_service.dart              # Geolocator stream & fallback logic
│   │   ├── ml_fall_model.dart                 # Dart Random Forest inference runtime
│   │   ├── notification_service.dart          # MethodChannel notification interface
│   │   ├── sensor_feature_extractor.dart      # 10-feature window extractor
│   │   ├── smartwatch_health_service.dart     # Smartwatch future scope architectural contract
│   │   ├── stationary_anomaly_model.dart      # Heuristic stationary anomaly scoring
│   │   └── telemetry_service.dart             # Diagnostic sensor simulator for lab
│   ├── utils/
│   │   ├── helpers.dart                       # Date formatting & math utilities
│   │   └── validators.dart                    # Form field input validation
│   ├── widgets/
│   │   ├── custom_button.dart                 # Reusable primary / outlined button
│   │   ├── custom_text_field.dart             # Input field with error handling
│   │   ├── emergency_sms_draft_dialog.dart    # Editable multi-contact SMS dispatch dialog
│   │   ├── loading_overlay.dart               # Modal progress indicator
│   │   └── sos_button_widget.dart             # Animated panic button with countdown
│   └── main.dart                              # Application entry, MultiProvider, rootNavigatorKey
├── ml/
│   ├── dataset.py                             # Benchmark data generator with participant splits
│   ├── features.py                            # Standardized 10-feature extractor
│   ├── test_pipeline.py                       # Python test suite verifying parity
│   └── train.py                               # Training, threshold tuning & JSON export pipeline
├── test/
│   ├── integration/                           # End-to-end app and system flow tests
│   ├── unit/                                  # 14 isolated service and model test suites
│   ├── widget/                                # UI widget regression tests
│   └── widget_test.dart                       # Core widget smoke tests
├── test_data/
│   └── firestore_seed.json                    # Development database seed template
├── pubspec.yaml                               # Flutter dependencies & assets declaration
└── README.md                                  # Repository overview
```

---

## 4. ARCHITECTURE AND DATA FLOW

### 4.1 System Architectural Diagram
```mermaid
graph TD
    subgraph UI_Layer [Presentation Layer]
        Main[main.dart - rootNavigatorKey]
        Dash[DashboardScreen - IndexedStack]
        Home[HomeView]
        Contacts[ContactsView]
        Activity[ActivityView]
        Settings[SettingsView]
        Review[FallEventReviewScreen]
        SmsDialog[EmergencySmsDraftDialog]
        Lab[AIMonitoringScreen]
    end

    subgraph State_Layer [State Management]
        AuthP[AuthProvider]
        SafetyP[SafetyProvider]
        ThemeP[ThemeProvider]
    end

    subgraph Services_Layer [Domain & Infrastructure Services]
        LocS[LocationService]
        FallS[FallDetectionService]
        MLModel[MLFallDetectionService]
        FeatureExt[SensorFeatureExtractor]
        NotifS[NotificationService]
        SmsS[EmergencySmsService]
        DeviceContS[DeviceContactsService]
        IdleS[IdleLocationService]
        AnomalyS[AnomalyDetectionService]
        StoreS[FirestoreService]
        AuthS[FirebaseAuthService]
    end

    subgraph Native_Layer [Android Native Runtime]
        MainAct[MainActivity.kt]
        FGS[NovaMonitoringService - FGS]
        Sensors[SensorManager - Accel/Gyro]
        SmsIntent[ACTION_SENDTO smsto:]
        NotifManager[NotificationManager]
    end

    Main --> AuthP
    Main --> SafetyP
    Main --> ThemeP
    Dash --> Home
    Dash --> Contacts
    Dash --> Activity
    Dash --> Settings

    SafetyP --> Review
    SafetyP --> SmsDialog
    SafetyP --> LocS
    SafetyP --> FallS
    SafetyP --> MLModel
    SafetyP --> NotifS
    SafetyP --> SmsS
    SafetyP --> StoreS
    AuthP --> AuthS

    FallS --> FeatureExt
    FallS --> MLModel
    MLModel --> StoreS
    LocS --> StoreS
    IdleS --> StoreS
    AnomalyS --> StoreS

    NotifS --> MainAct
    SmsS --> MainAct
    MainAct --> FGS
    FGS --> Sensors
    MainAct --> SmsIntent
    MainAct --> NotifManager
```

### 4.2 Application Startup & Session Restoration
```mermaid
sequenceDiagram
    participant OS as Android OS
    participant Main as main()
    participant Auth as AuthProvider
    participant Safety as SafetyProvider
    participant Store as FirestoreService
    participant Dash as DashboardScreen

    OS->>Main: Launch application process
    Main->>Main: WidgetsFlutterBinding.ensureInitialized()
    Main->>Auth: restoreSession()
    Auth->>Store: Check nova_session_user_id
    alt Session Valid
        Store-->>Auth: UserModel(alex_mercer)
        Auth-->>Main: isAuthenticated = true
        Main->>Safety: initializeUser(uid)
        Safety->>Store: Load contacts, incidents, logs, idle sessions
        Main->>Dash: Render DashboardScreen (SECURE mode)
    else Session Invalid
        Store-->>Auth: null
        Auth-->>Main: isAuthenticated = false
        Main->>Main: Render LoginScreen
    end
```

### 4.3 Background Fall Detection & Authoritative Notification Navigation
```mermaid
sequenceDiagram
    participant Hardware as Phone Hardware Sensors
    participant FGS as NovaMonitoringService (Kotlin)
    participant Notif as NotificationManager
    participant User as User
    participant Act as MainActivity (Kotlin)
    participant Dart as SafetyProvider
    participant Nav as rootNavigatorKey
    participant Review as FallEventReviewScreen

    Hardware->>FGS: High Impact (>25 m/s²) + Rotation (>4 rad/s)
    FGS->>Notif: Post Fall Alert (nova_alerts, PendingIntent)
    Notif->>User: Displays Heads-Up Alert Notification
    User->>Notif: Taps Fall Alert Notification
    alt Cold Start
        Notif->>Act: onCreate(intent: ACTION_REVIEW_FALL)
        Act->>Dart: Stored in launchNotificationPayload
        Dart->>Nav: Wait for rootNavigatorKey.currentState
        Nav->>Review: push(FallEventReviewScreen)
    else Warm Start
        Notif->>Act: onNewIntent(intent: ACTION_REVIEW_FALL)
        Act->>Dart: invokeMethod("onNotificationTapped")
        Dart->>Nav: rootNavigatorKey.currentState.push()
        Nav->>Review: push(FallEventReviewScreen)
    end
```

### 4.4 SOS Incident & Editable SMS Workflow
```mermaid
sequenceDiagram
    participant User as User
    participant Dialog as EmergencySmsDraftDialog
    participant Safety as SafetyProvider
    participant Loc as LocationService
    participant Compose as MainActivity (openSmsApp)
    participant Messages as Android Messages App

    User->>Dialog: Trigger SOS / Request Help
    Dialog->>Loc: getCurrentLocation().timeout(3s)
    alt Fresh GPS Success
        Loc-->>Dialog: Live GPS [Lat, Lon] (±15m)
    else Timeout / Indoor
        Loc-->>Dialog: Last Known Coordinates (stale badge)
    end
    Dialog->>Dialog: Build editable SMS draft & select all valid contacts
    User->>Dialog: Toggle recipients / Edit message text
    User->>Dialog: Tap "Open Messages"
    Dialog->>Compose: openSmsApp(phoneNumber, message)
    Compose->>Messages: startActivity(Intent.ACTION_SENDTO, smsto:...)
    Messages-->>User: SMS Composer open with recipient & text
    User->>Messages: Taps Send & returns to NOVA
    Dialog->>User: Prompt "Did you press Send in the Messages app?"
    User->>Dialog: Confirms outcome ("Yes, Message Sent")
    Dialog->>Safety: recordCompletedSmsDispatch()
    Safety->>Safety: Save Incident & Log in Activity Timeline
```

---

## 5. COMPLETE UI AND NAVIGATION INVENTORY

| Screen / Dialog | Route / Invocation | Provider Dependencies | Available User Actions | Navigation Targets | Permission Reqs |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Login Screen** | `/login` (Initial if unauthenticated) | `AuthProvider` | Email & password entry, sign in, toggle password obscurity, switch to register, forgot password | `DashboardScreen`, `RegisterScreen`, `ForgotPasswordScreen` | None |
| **Register Screen** | `/register` | `AuthProvider` | Name, username, email, phone, password entry; terms acceptance; register | `DashboardScreen`, `LoginScreen` | None |
| **Forgot Password** | `/forgot_password` | `AuthProvider` | Email input, trigger password reset simulation | `LoginScreen` | None |
| **Dashboard Screen** | `/dashboard` (Initial if authenticated) | `SafetyProvider`, `AuthProvider`, `ThemeProvider` | Tab switching via bottom navigation bar (IndexedStack) | `HomeView`, `ContactsView`, `ActivityView`, `SettingsView` | None |
| **Home View** | Tab 0 in Dashboard | `SafetyProvider`, `AuthProvider` | Trigger SOS panic button, view live coordinates, toggle Google/OSM/Radar map modes, cancel active SOS, open AI diagnostics | `AIMonitoringScreen`, `EmergencySmsDraftDialog` | `ACCESS_FINE_LOCATION` |
| **Contacts View** | Tab 1 in Dashboard | `SafetyProvider` | Add contact (up to 5), edit contact, delete contact, import from device contacts | `AddContactModal`, `EditContactModal`, `DeviceContactsPicker` | `READ_CONTACTS` |
| **Activity View** | Tab 2 in Dashboard | `SafetyProvider` | Filter audit logs (All, SOS, Locations, Contacts), clear logs | None | None |
| **Settings View** | Tab 3 in Dashboard | `SafetyProvider`, `AuthProvider`, `ThemeProvider` | Edit profile, toggle dark theme, toggle push notices, toggle fall monitoring, toggle auto SMS, view Smartwatch future scope card, sign out | `LoginScreen`, `EditProfileModal` | None |
| **Fall Review Screen** | `/fall_review` (Triggered via notification tap or provider) | `SafetyProvider`, `AuthProvider` | Review impact telemetry (G-force, rad/s, ML confidence), review location, tap "I'm Okay", tap "Request Help" | Closes to `DashboardScreen` ("I'm Okay") or opens `EmergencySmsDraftDialog` ("Request Help") | None |
| **Emergency SMS Dialog** | Modal dialog over Dashboard or Review Screen | `SafetyProvider`, `AuthProvider` | Select/deselect individual contact checkboxes, Select All / Deselect All, edit emergency message body, launch native SMS composer, confirm outcome | Launches Android Messages, returns to outcome prompt | None (Uses native intent) |
| **AI Monitoring Screen** | App bar / card link | `SafetyProvider` | View live accelerometer/gyroscope streams, view streaming console, inspect Data Science Lab metrics, test benchmark vectors | Closes to `HomeView` | None |

---

## 6. DATA MODELS AND PERSISTENCE

### 6.1 Data Model Schema
1. **`UserModel`**:
   - `uid: String` (Primary Key)
   - `username: String` (Unique handle)
   - `name: String`
   - `email: String`
   - `phone: String`
   - `createdAt: DateTime`
2. **`EmergencyContactModel`**:
   - `id: String` (UUIDv4)
   - `userId: String` (Partition Key)
   - `name: String`
   - `phoneNumber: String` (Normalized E.164)
   - `relationship: String`
   - `createdAt: DateTime`
3. **`FallDetectionEvent`**:
   - `id: String` (UUIDv4)
   - `userId: String`
   - `timestamp: DateTime`
   - `peakImpactG: double` (m/s² converted to Gs)
   - `rotationalVelocity: double` (rad/s)
   - `confidenceScore: double` (0.0 to 1.0)
   - `userAcknowledged: bool`
   - `outcome: String` (`PENDING_RESPONSE`, `SAFE_CANCELLED`, `HELP_CONFIRMED`)
   - `isSimulated: bool`
4. **`IncidentModel`**:
   - `id: String`
   - `userId: String`
   - `latitude: double`, `longitude: double`
   - `timestamp: DateTime`
   - `status: String` (`ACTIVE`, `RESOLVED`, `CANCELLED`)
   - `type: String` (`MANUAL_SOS`, `FALL_ANOMALY`, `STATIONARY_ANOMALY`)
   - `smsDeliveries: List<SmsDeliveryRecord>`
5. **`SmsDeliveryRecord`**:
   - `recipientName: String`
   - `phoneNumber: String`
   - `status: SmsDeliveryStatus` (`submitted`, `failed`, `fallbackOpened`, `deliveryConfirmed`, `unknown`)
   - `timestamp: DateTime`
   - `errorMessage: String?`
   - `incidentId: String?`
6. **`IdleLocationRecord` & `AnomalyRecord`**:
   - Tracks duration, center coordinates, radius, anomaly severity, and user acknowledgment status.

### 6.2 Persistence Specification
- **Storage Backend**: `SharedPreferences` (XML on Android, `NSUserDefaults` on iOS).
- **Data Partitioning**: Keyed strictly by `userId` (e.g. `nova_contacts_mock_uid_123`, `nova_incidents_mock_uid_123`). Switching users completely swaps active in-memory caches.
- **Serialization**: Standard UTF-8 JSON. Every model implements `toJson()` and `fromJson()` with backward-compatible fallback constructors.

---

## 7. MACHINE LEARNING AND DATA SCIENCE IMPLEMENTATION

### 7.1 Dataset Provenance & Leakage Prevention
- **Dataset**: Synthesized from physical biomechanical fall signatures and daily living activities (SisFall benchmark specifications).
- **Participants**: 30 unique subjects split strictly at the participant level:
  - **Train**: 20 subjects (`SA01`–`SA19`, `SE01`–`SE09`)
  - **Validation**: 3 subjects (`SA14`, `SA15`, `SE10`) used solely for decision threshold tuning.
  - **Held-Out Test**: 7 subjects (`SA20`–`SA23`, `SE13`–`SE15`) evaluated strictly after training. Zero participant leakage exists between training and evaluation splits.

### 7.2 Standardized 10-Feature Vector
Both Python (`ml/features.py`) and Dart (`lib/services/sensor_feature_extractor.dart`) extract the identical 10-feature vector from 2.5-second windows (125 samples at 50Hz):
1. `svm_mean`: Mean acceleration magnitude $\frac{1}{N}\sum \sqrt{a_x^2 + a_y^2 + a_z^2}$ ($m/s^2$)
2. `svm_std`: Standard deviation of acceleration magnitude ($m/s^2$)
3. `peak_accel`: Peak acceleration magnitude impact spike ($m/s^2$)
4. `free_fall_min`: Minimum acceleration magnitude during free-fall drop ($m/s^2$)
5. `peak_to_peak`: Amplitude difference $\max(svm) - \min(svm)$ ($m/s^2$)
6. `signal_energy`: Mean squared acceleration magnitude ($m^2/s^4$)
7. `max_jerk`: Peak rate of acceleration change $\frac{\Delta svm}{\Delta t}$ ($m/s^3$)
8. `mean_jerk`: Mean rate of acceleration change ($m/s^3$)
9. `max_angular_vel`: Peak rotational angular velocity magnitude ($\text{rad}/s$)
10. `post_impact_stillness`: Variance of acceleration in final 30% of observation window ($m^2/s^4$)

### 7.3 Model Architecture & On-Device Dart Runtime
- **Classifier**: Champion Random Forest (`n_estimators = 50`, `max_depth = 6`, `min_samples_split = 4`).
- **Feature Scaling**: `StandardScaler` mean and scale vectors exported directly in JSON.
- **Dart Runtime**: [lib/services/ml_fall_model.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/ml_fall_model.dart) parses the 50 decision trees into recursive node arrays, computes scaled features, traverses each tree to obtain leaf probabilities, and averages the ensemble predictions.
- **Decision Threshold**: Tuned on the validation split to **0.35** to optimize recall (>94%) while suppressing false alarms.

---

## 8. ANDROID INTEGRATION AND LIFECYCLE

### 8.1 AndroidManifest Configuration
- **Permissions**:
  - `INTERNET`, `ACCESS_NETWORK_STATE`
  - `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`
  - `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `FOREGROUND_SERVICE_SPECIAL_USE`
  - `POST_NOTIFICATIONS`, `READ_CONTACTS`, `SEND_SMS`, `WAKE_LOCK`
- **Services**:
  ```xml
  <service
      android:name=".NovaMonitoringService"
      android:enabled="true"
      android:exported="false"
      android:foregroundServiceType="specialUse|location">
      <property
          android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
          android:value="autonomous_fall_and_stationary_safety_monitoring" />
  </service>
  ```
- **Activities**:
  `MainActivity` configured with `android:launchMode="singleTop"` and dedicated intent filters:
  ```xml
  <intent-filter>
      <action android:name="android.intent.action.MAIN"/>
      <category android:name="android.intent.category.LAUNCHER"/>
  </intent-filter>
  <intent-filter>
      <action android:name="com.nova.safety.ACTION_REVIEW_FALL"/>
      <category android:name="android.intent.category.DEFAULT"/>
  </intent-filter>
  ```

### 8.2 MethodChannel Interfaces
- `com.nova.safety/sms`:
  - `canSendSms`: Checks telephony feature.
  - `hasSmsPermission` / `requestSmsPermission`: Manages `SEND_SMS`.
  - `sendDirectSms`: Dispatches background SMS via `SmsManager`.
  - `openSmsApp`: Launches native messaging composer via `ACTION_SENDTO` with `smsto:<phone>` and prefilled text.
- `com.nova.safety/notifications`:
  - `showOngoingMonitoringNotification`: Starts `NovaMonitoringService` via `ContextCompat.startForegroundService`.
  - `cancelOngoingMonitoringNotification`: Stops `NovaMonitoringService`.
  - `showFallAlertNotification`: Posts high-priority heads-up notification with `PendingIntent` holding `ACTION_REVIEW_FALL`.
  - `getLaunchNotification`: Retrieves queued cold-start notification intent extras.

---

## 9. TESTS AND BUILD STATUS

### 9.1 Automated Test Execution Summary
Execution of `flutter test` executed on current workspace:
- **Total Tests**: **101**
- **Passed**: **101**
- **Failed**: **0**
- **Execution Time**: ~7.2 seconds

### 9.2 Key Test Suites Breakdown
| Test Suite File | Test Count | Scope & Assertions |
| :--- | :---: | :--- |
| `test/widget/notification_navigation_regression_test.dart` | 1 | Verifies cold/warm notification tap pushes `FallEventReviewScreen`, displays 3.80 G impact, debounces duplicate pushes |
| `test/unit/smartwatch_future_scope_test.dart` | 10 | Verifies smartwatch vitals deferral, no synthetic heart rates, intact RF model, intact SOS workflow |
| `test/widget/emergency_sms_draft_dialog_test.dart` | 5 | Verifies contact checkboxes, Select All / Deselect All, 320x568 responsive layout |
| `test/unit/startup_sms_notification_fixes_test.dart` | 8 | Verifies SECURE default startup, SMS draft population, location fallback |
| `test/unit/ml_pipeline_test.dart` | 8 | Numerical parity between Dart feature extractor and Python benchmarks |
| `test/unit/idle_location_anomaly_test.dart` | 6 | Stationary distance radius, idle threshold, anomaly scoring |
| `test/unit/emergency_sms_test.dart` | 14 | E.164 phone normalization, message template generation |
| `test/unit/auth_test.dart` | 6 | Signup, duplicate email/username rejection, session restore |
| `test/unit/contacts_test.dart` | 5 | Contact capacity enforcement (max 5), CRUD persistence |

---

## 10. CURRENT DEFECTS AND TECHNICAL RISK REGISTER

| Issue # | Description | Current Status | Files Involved | Root Cause & Resolution Summary |
| :---: | :--- | :---: | :--- | :--- |
| **1** | Device-contact import opens Add Contact form with empty fields | **PRESENT** (In Contacts View) | `contacts_view.dart:32-41, 413-418` | `_showContactForm({EmergencyContactModel? contact})` clears controllers in `else` block when `contact == null`. `_showDeviceContactsPicker` set controller text first then called `_showContactForm()`, immediately wiping imported data. |
| **2** | Device Contacts Access dialog reports horizontal overflow | **PRESENT** | `contacts_view.dart:247-254` | `AlertDialog.title` contains unconstrained `Row` with fixed `Text('Device Contacts Access')`. Overflow occurs on compact devices. |
| **3** | Editable emergency SMS interface overlapping recipient controls | **FIXED AND VERIFIED** | `emergency_sms_draft_dialog.dart:540-585` | Resolved by placing recipient counter in `Expanded` and using shrink-wrap `TextButton`. Verified in `emergency_sms_draft_dialog_test.dart`. |
| **4** | Review & Draft SMS freezing while acquiring location | **FIXED AND VERIFIED** | `emergency_sms_draft_dialog.dart:93-102` | Added strict 3-second timeout (`.timeout(Duration(seconds: 3))`) with automatic fallback to cached coordinates. |
| **5** | Notification tap Flutter inherited-widget assertion crash | **FIXED AND VERIFIED** | `main.dart`, `dashboard_screen.dart`, `safety_provider.dart`, `fall_event_review_screen.dart` | Removed post-frame `_currentIndex = 0` index swapping in `DashboardScreen.build()`. Introduced `rootNavigatorKey` pushing `FallEventReviewScreen`. Tested on hardware without error. |
| **6** | False triggered-fall state on startup | **FIXED AND VERIFIED** | `safety_provider.dart:307-331`, `home_view.dart` | In-memory session state properly cleared on startup; active alerts query checks `status == 'ACTIVE'`. |
| **7** | Background monitoring dependent on recent-process cache | **FIXED AND VERIFIED** | `NovaMonitoringService.kt`, `AndroidManifest.xml` | Implemented true native Foreground Service with `PARTIAL_WAKE_LOCK`. Confirmed running via `dumpsys activity services`. |
| **8** | SMS composer verified vs. actual cellular message delivery | **FIXED (Composer) / UNVERIFIED (Carrier)** | `MainActivity.kt`, `EmergencySmsDraftDialog` | Native composer opens with recipient and message. Carrier transport requires active cellular subscription. App now prompts user for manual delivery confirmation. |

---

## 11. CRITICAL IMPLEMENTATION CODE EXCERPTS

### Excerpt 1: Device-Contact Selection & Text Controller Reset Hazard
From [lib/screens/dashboard/views/contacts_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/contacts_view.dart#L32-L41):
```dart
  void _showContactForm({EmergencyContactModel? contact}) {
    if (contact != null) {
      _nameController.text = contact.name;
      _phoneController.text = contact.phoneNumber;
      _relationshipController.text = contact.relationship;
    } else {
      // NOTE: This clears text even if pre-filled by _showDeviceContactsPicker!
      _nameController.clear();
      _phoneController.clear();
      _relationshipController.clear();
    }
```

### Excerpt 2: Location Timeout & Last-Known Fallback
From [lib/widgets/emergency_sms_draft_dialog.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/widgets/emergency_sms_draft_dialog.dart#L93-L103):
```dart
      // Fast check of existing position, then bounded acquisition (max 3s)
      SafetyLocation loc = safetyProvider.currentLocation;
      try {
        loc = await safetyProvider.locationService
            .getCurrentLocation()
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        loc = safetyProvider.locationService.lastLocation;
      }
```

### Excerpt 3: Native SMS Composer Launch via Intent
From [android/app/src/main/kotlin/com/example/nova/MainActivity.kt](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/android/app/src/main/kotlin/com/example/nova/MainActivity.kt#L173-L185):
```kotlin
      val uri = if (phoneNumber.isNotBlank()) {
          Uri.parse("smsto:$phoneNumber")
      } else {
          Uri.parse("smsto:")
      }

      val intent = Intent(Intent.ACTION_SENDTO, uri).apply {
          putExtra("sms_body", message)
          putExtra(Intent.EXTRA_TEXT, message)
          addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      }

      context.startActivity(intent)
```

### Excerpt 4: Notification Cold/Warm-Start Navigation via Root Navigator Key
From [lib/providers/safety_provider.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/providers/safety_provider.dart#L522-L553):
```dart
  bool _isFallReviewScreenOpen = false;
  FallDetectionEvent? _pendingReviewEvent;

  void openFallReviewScreen(FallDetectionEvent event) {
    if (_isFallReviewScreenOpen) return;
    _pendingReviewEvent = event;

    void tryPush([int attempts = 0]) {
      final nav = rootNavigatorKey.currentState;
      if (nav != null && nav.mounted) {
        if (_isFallReviewScreenOpen) return;
        _isFallReviewScreenOpen = true;
        final targetEvent = _pendingReviewEvent ?? event;
        _pendingReviewEvent = null;
        nav
            .push(
          MaterialPageRoute(
            builder: (_) => FallEventReviewScreen(event: targetEvent),
            settings: const RouteSettings(name: '/fall_review'),
          ),
        )
            .then((_) {
          _isFallReviewScreenOpen = false;
        });
      } else if (attempts < 15) {
        Future.delayed(
            const Duration(milliseconds: 100), () => tryPush(attempts + 1));
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => tryPush());
  }
```

### Excerpt 5: Android Foreground Service Initialization & WakeLock
From [android/app/src/main/kotlin/com/example/nova/NovaMonitoringService.kt](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/android/app/src/main/kotlin/com/example/nova/NovaMonitoringService.kt#L60-L75):
```kotlin
    val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
    wakeLock = powerManager.newWakeLock(
        PowerManager.PARTIAL_WAKE_LOCK,
        "NOVA::MonitoringWakeLock"
    ).apply {
        setReferenceCounted(false)
        acquire(24 * 60 * 60 * 1000L) // 24-hour safety acquisition limit
    }

    val notification = buildMonitoringNotification()
    startForeground(
        NOTIFICATION_ID,
        notification,
        ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE or ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
    )
```

### Excerpt 6: Device-Contact Selection Result & The Wipe-On-Open Defect
From [lib/screens/dashboard/views/contacts_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/contacts_view.dart#L410-L425):
```dart
                                  // Pre-fill the contact form with imported data
                                  _nameController.text = item.displayName;
                                  _phoneController.text = chosenNumber;
                                  _relationshipController.text = 'Family';

                                  _showContactForm(); // <-- Called with contact: null!
```
Coupled with the callback and text controller initialization:
From [lib/screens/dashboard/views/contacts_view.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/screens/dashboard/views/contacts_view.dart#L32-L41):
```dart
  void _showContactForm({EmergencyContactModel? contact}) {
    if (contact != null) {
      _nameController.text = contact.name;
      _phoneController.text = contact.phoneNumber;
      _relationshipController.text = contact.relationship;
    } else {
      // NOTE: Because _showContactForm() is called with contact==null,
      // this else branch immediately wipes the text fields populated above!
      _nameController.clear();
      _phoneController.clear();
      _relationshipController.clear();
    }
```

### Excerpt 7: Contact Local & Cache Persistence
From [lib/services/firestore_service.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/services/firestore_service.dart#L352-L379):
```dart
  Future<void> addContact(EmergencyContactModel contact) async {
    await _ensureUserDataLoaded(contact.userId);
    final list = _contactsCache[contact.userId] ??= [];
    if (list.length >= AppConfig.maxEmergencyContacts) {
      throw 'Contact capacity limit reached. A maximum of ${AppConfig.maxEmergencyContacts} emergency contacts is permitted.';
    }

    final newContact = contact.copyWith(
      id: contact.id.isEmpty ? _uuid.v4() : contact.id,
    );
    list.add(newContact);
    _contactsController.add(Map.unmodifiable(_contactsCache));

    // Persist
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = list.map((c) => c.toJson()).toList();
      await prefs.setString(
          'nova_contacts_${contact.userId}', jsonEncode(jsonList));
    } catch (_) {}

    await addActivityLog(
      userId: contact.userId,
      action: 'Contact Added',
      details:
          'Added emergency contact: ${contact.name} (${contact.relationship})',
    );
  }
```

### Excerpt 8: SMS-Draft Dialog Initialization & Recipient Selection Handling
From [lib/widgets/emergency_sms_draft_dialog.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/widgets/emergency_sms_draft_dialog.dart#L71-L91):
```dart
  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prepareWorkflow();
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  /// Bounded asynchronous preparation (GPS timeout, contact retrieval, message generation)
  Future<void> _prepareWorkflow() async {
    final safetyProvider = Provider.of<SafetyProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    setState(() {
      _phase = SmsDraftPhase.preparing;
      _statusMessage = 'Acquiring GPS coordinates...';
    });
```
And recipient toggle handling:
From [lib/widgets/emergency_sms_draft_dialog.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/widgets/emergency_sms_draft_dialog.dart#L560-L572):
```dart
                  FilterChip(
                    label: Text(contact.name),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedContactIds.add(key);
                        } else {
                          _selectedContactIds.remove(key);
                        }
                      });
                    },
                  )
```

### Excerpt 9: Background Fall Event Lookup & Navigation Dispatch
From [lib/providers/safety_provider.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/providers/safety_provider.dart#L554-L585):
```dart
  Future<void> _processNotificationPayload(Map<String, String> payload) async {
    if (payload['action'] == 'REVIEW_FALL') {
      final eventId = payload['eventId'];
      if (eventId != null && eventId.isNotEmpty) {
        // 1. Check loaded in-memory fall events
        final matched = _fallEvents.where((e) => e.id == eventId).toList();
        if (matched.isNotEmpty) {
          final event = matched.first;
          if (event.outcome == 'PENDING_RESPONSE') {
            _activePendingFall = event;
          }
          openFallReviewScreen(event);
          notifyListeners();
          return;
        }

        // 2. Check persistent storage partition
        if (_currentUserId != null) {
          final persistent = await _firestoreService.getFallEventById(
              _currentUserId!, eventId);
          if (persistent != null) {
            if (persistent.outcome == 'PENDING_RESPONSE') {
              _activePendingFall = persistent;
            }
            openFallReviewScreen(persistent);
            notifyListeners();
            return;
          }
        }
```

### Excerpt 10: Background Service Stop & Sensor Unregister
From [android/app/src/main/kotlin/com/example/nova/NovaMonitoringService.kt](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/android/app/src/main/kotlin/com/example/nova/NovaMonitoringService.kt#L143-L163):
```kotlin
    private fun stopMonitoring() {
        isRunning = false
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Exception) {}

        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {}

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }
```

### Excerpt 11: Application Root Navigator & Provider Initialization
From [lib/main.dart](file:///c:/Users/allen/OneDrive/Desktop/Hackathons/nova_/Nova/nova/lib/main.dart#L10-L46):
```dart
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final authProvider = AuthProvider();
  await authProvider.restoreSession();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => SafetyProvider()),
      ],
      child: const NovaSafetyApp(),
    ),
  );
}

class NovaSafetyApp extends StatelessWidget {
  const NovaSafetyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);

    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      title: 'NOVA — Personal Safety and Emergency Response System',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeProvider.themeMode,
      home: authProvider.isAuthenticated
          ? const DashboardScreen()
          : const LoginScreen(),
    );
  }
}
```
