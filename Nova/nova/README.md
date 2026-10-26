# NOVA — Personal Safety and Emergency Response System

[![Flutter](https://img.shields.io/badge/Flutter-3.47.8-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13.7-0175C2?logo=dart)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20(API%2021--36)-3DDC84?logo=android)](https://developer.android.com)
[![Tests](https://img.shields.io/badge/Tests-121%20Passed-4CAF50?logo=checkmarx)](test/)
[![ML Model](https://img.shields.io/badge/Model-Random%20Forest%20(v1.2.0)-FF6F00?logo=scikitlearn)](ml/)

NOVA is a safety-critical mobile emergency response system designed for Android and built with Flutter. It combines on-device machine learning (Random Forest fall detection), contextual location anomaly detection, native Android foreground monitoring, emergency contact circle management, and an editable emergency SMS drafting workflow.

NOVA is architected as an **offline-first application**: authentication, persistence, sensor feature extraction, and ML inference run entirely on-device without hard dependencies on external cloud infrastructure.

Authentication is a local demonstration feature, not production authentication: the built-in sample account and test passwords are mock credentials, and account data is stored on-device. Do not reuse real passwords or treat this service as a secure identity system.

---

## 📋 Table of Contents

1. [Project Overview](#1-project-overview)
2. [Main Features](#2-main-features)
3. [Technology Stack](#3-technology-stack)
4. [Architecture Overview](#4-architecture-overview)
5. [Important Source Directories](#5-important-source-directories)
6. [Prerequisites](#6-prerequisites)
7. [Installation Instructions](#7-installation-instructions)
8. [How to Run the Application](#8-how-to-run-the-application)
9. [How to Run Tests](#9-how-to-run-tests)
10. [How to Build an APK](#10-how-to-build-an-apk)
11. [Permissions & Device Access](#11-permissions--device-access)
12. [Google Maps & Offline Radar Configuration](#12-google-maps--offline-radar-configuration)
13. [Emergency SMS Composition Workflow](#13-emergency-sms-composition-workflow)
14. [Background Fall-Monitoring Architecture & Limitations](#14-background-fall-monitoring-architecture--limitations)
15. [Data Science & Machine Learning Pipeline](#15-data-science--machine-learning-pipeline)
16. [Smartwatch Health Monitoring (Future Scope)](#16-smartwatch-health-monitoring-future-scope)
17. [Known Limitations](#17-known-limitations)
18. [Troubleshooting Guide](#18-troubleshooting-guide)
19. [License Decision Notice](#19-license-decision-notice)

---

## 1. Project Overview

NOVA safeguards individuals during transit, daily routines, and emergencies. When an acute fall occurs or an emergency trigger is confirmed, NOVA identifies the event, alerts the user with an override countdown, prepares an editable emergency message with live GPS coordinates, and opens the native Android messaging composer to dispatch alerts to designated emergency contacts.

---

## 2. Main Features

- **On-Device Fall Detection (NOVA-FallNet v1.2.0)**: 50-tree Random Forest evaluating 10 standardized spatiotemporal and rotational features extracted over 2.5-second sliding windows (97.5% test accuracy on SisFall benchmark).
- **Contextual Stationary Anomaly Detection**: Monitors unusual stationary periods away from safe zones during active travel journeys.
- **Native Android Foreground Service**: Continuous background sensor monitoring (`NovaMonitoringService`) with Partial WakeLock and Android 14+ special use declarations.
- **Emergency Dispatch & SOS Management**: High-visibility SOS trigger, 15-second abort countdown dialog, and editable SMS draft modal.
- **Emergency Circle Management**: 5-contact capacity limit, duplicate phone number validation, and direct native Android device-contact selection.
- **Hybrid Mapping & Radar Fallback**: Dynamic engine switching between Google Maps (vector), OpenStreetMap (raster), and an animated offline mathematical Radar sweep.
- **Session & Profile Persistence**: Local demo authentication with duplicate-account checks, profile editing, and user-specific data partitions; it is not a production identity system.
- **Data Science Lab**: Built-in screen for inspecting model weights, confusion matrices, baseline comparisons, synthetic fall simulations, and evaluation artifacts.
- **Material 3 Design System**: Curated dark and light themes using Outfit typography and high-visibility safety palettes.

---

## 3. Technology Stack

| Layer | Technologies / Packages |
| :--- | :--- |
| **Mobile Framework** | Flutter 3.47.8 / Dart 3.13.7 |
| **State Management** | Provider 6.1.2 |
| **Local Persistence** | SharedPreferences 2.2.3 |
| **Mapping & Location** | Geolocator 12.0.0, Flutter Map 8.3.2, LatLong2 0.10.1, Google Maps Flutter 2.6.1 |
| **Hardware Sensors** | Sensors Plus 7.1.1, Battery Plus 6.0.1, Flutter Contacts 2.6.0 |
| **Typography & Icons**| Google Fonts 6.2.1 (Outfit), Cupertino Icons 1.0.2 |
| **Native Android** | Kotlin 2.2.20, AGP 8.11.1, Gradle 9.0.0, Android SDK API 36 |
| **Data Science / ML** | Python 3.11+, NumPy, Scikit-Learn (SisFall Dataset) |

---

## 4. Architecture Overview

NOVA follows a layered architectural pattern with unidirectional data flow:
```
[ Presentation (Screens & Widgets) ]
                 ▲
                 │ (listen: true / Consumer)
[ State Layer (AuthProvider, SafetyProvider, ThemeProvider) ]
                 │
                 ▼ (Calls)
[ Service Layer (FirestoreService, FallDetectionService, LocationService, etc.) ]
                 │
       ┌─────────┴─────────┐
       ▼                   ▼
[ Local Storage ]   [ Native Android (MainActivity.kt & NovaMonitoringService.kt) ]
```

Detailed architectural specifications and a Mermaid diagram are available in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

---

## 5. Important Source Directories

```text
nova/
├── lib/
│   ├── main.dart                  # App bootstrap and provider registration
│   ├── constants/                 # Colors, themes, string tokens, and policy constants
│   ├── models/                    # Data contracts (User, Contact, Incident, FallEvent, etc.)
│   ├── providers/                 # State management (Auth, Safety, Theme)
│   ├── screens/
│   │   ├── auth/                  # Login, registration, password recovery
│   │   ├── dashboard/             # Main navigation host and 4 primary views (Home, Contacts, Activity, Settings)
│   │   ├── ai_monitoring/         # Data Science Lab and model inspection screen
│   │   └── safety/                # Fall event review and countdown confirmation screen
│   ├── services/                  # Fall detection, location, SMS, battery, and persistence
│   ├── utils/                     # Validators and helpers
│   └── widgets/                   # SOS button, custom buttons, text fields, and SMS draft dialog
├── android/                       # Native Android project, Kotlin services, and manifest
├── assets/
│   └── ml/                        # Exported Random Forest model and evaluation artifacts
├── ml/                            # Python data science training, dataset generation, and tests
├── test/
│   ├── unit/                      # Business logic, models, and service unit tests
│   ├── widget/                    # UI component and regression tests
│   └── integration/               # Multi-screen end-to-end integration flows
└── docs/                          # Architecture, ML, Android, and Testing documentation
```

---

## 6. Prerequisites

- **Flutter SDK**: `>= 3.0.0` (Verified on Flutter `3.47.8`, Dart `3.13.7`).
- **Android SDK**: API level 34+ (compileSdk: 36, targetSdk: 36, minSdk: 21).
- **Java Development Kit**: JDK 17 (JavaVersion.VERSION_17).
- **Python**: 3.10+ (required only if running or modifying the ML training scripts in `ml/`).

---

## 7. Installation Instructions

1. Clone or copy the repository to your local workspace.
2. Navigate to the Flutter project root:
   ```bash
   cd Nova/nova
   ```
3. Fetch Flutter dependencies:
   ```bash
   flutter pub get
   ```
4. Verify Flutter environment:
   ```bash
   flutter doctor
   ```

---

## 8. How to Run the Application

Inspect connected devices or emulators:
```bash
flutter devices
```

Launch NOVA on your chosen device:
```bash
flutter run -d <device-id>
```
*Example for physical Android device:*
```bash
flutter run -d 10BG5G0NMG001NP
```

---

## 9. How to Run Tests

### Run all Flutter tests:
```bash
flutter test
```
*Current test suite: 121 unit, widget, and integration tests (100% PASS).*

### Run Python ML pipeline tests:
```bash
python ml/test_pipeline.py
```
*Current test suite: 5 pipeline validation tests (100% PASS).*

For detailed testing documentation and physical device verification steps, see [docs/TESTING.md](docs/TESTING.md).

---

## 10. How to Build an APK

Build a debug APK for development and evaluation:
```bash
flutter build apk --debug
```
*Generated output artifact:*
`build/app/outputs/flutter-apk/app-debug.apk`

---

## 11. Permissions & Device Access

NOVA requires the following permissions declared in `AndroidManifest.xml`:

| Permission | Purpose |
| :--- | :--- |
| `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` | Live GPS tracking and emergency coordinate tagging |
| `POST_NOTIFICATIONS` | Android 13+ fall alerts and ongoing service status |
| `READ_CONTACTS` | Device contact picker for emergency circle |
| `SEND_SMS` | Direct background SMS transmission (optional) |
| `FOREGROUND_SERVICE` & `FOREGROUND_SERVICE_LOCATION` | Continuous location updates during background monitoring |
| `FOREGROUND_SERVICE_SPECIAL_USE` | Android 14+ autonomous sensor fall monitoring |
| `WAKE_LOCK` | CPU wake lock to allow sensor calculations while screen is locked |

Runtime prompts are requested dynamically when the user accesses corresponding features.

---

## 12. Google Maps & Offline Radar Configuration

NOVA includes native Google Maps support. The committed manifest contains only a placeholder. To enable Google Maps locally, replace the placeholder value in `android/app/src/main/AndroidManifest.xml` with your own key before building. Do not commit the working key; Android client keys are extractable from compiled APKs, so restrict the key in Google Cloud Console to the **Maps SDK for Android**, the application ID (`com.example.nova`), and the SHA-1 fingerprint(s) of the signing certificate(s) used for the app.

The manifest entry is:
```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="YOUR_GOOGLE_MAPS_API_KEY" />
```

Use separate Google Cloud keys as appropriate for debug and release signing certificates. In Android Studio, use the Gradle `signingReport` task to identify the certificate fingerprints. If you have shared a real key publicly, rotate it and remove or disable the exposed key after updating its consumers.

### Fallback Guarantee
If an API key is missing or internet is unavailable, NOVA never crashes:
- Users can switch to **OpenStreetMap** for cached vector/raster tiles.
- In zero-connectivity conditions, the **Mathematical Radar Sweep** displays local coordinates and heading visually.

---

## 13. Emergency SMS Composition Workflow

NOVA clearly separates composer launch from message delivery:

1. **Trigger**: An SOS is confirmed or a fall alert countdown expires.
2. **Review & Draft Dialog**: An interactive dialog presents preselected emergency contacts, prefilled GPS coordinates, and an editable message body.
3. **Native Composer Invocation**: Tapping "Open SMS App" sends an `Intent.ACTION_SENDTO` (`smsto:<recipient>`) containing the message body.
4. **User Action**: The native Android Messages app opens. The user inspects the draft and taps **Send**.
5. **Delivery Clarification**: NOVA guarantees reliable intent handoff to the native SMS application. Final delivery confirmation is subject to carrier network conditions and recipient device availability. Direct automated SMS sending is also supported via `SmsManager` when `SEND_SMS` runtime permission is granted.

---

## 14. Background Fall-Monitoring Architecture & Limitations

NOVA implements a dedicated Android Foreground Service (`NovaMonitoringService`):
- Runs with low-priority notification channel (`nova_monitoring`) to keep the service alive.
- Listens to hardware `Sensor.TYPE_ACCELEROMETER` and `Sensor.TYPE_GYROSCOPE`.
- Holds a `PARTIAL_WAKE_LOCK` for sensor calculations while the display is dark.

### Known Platform Limitations
- **OEM Battery Optimizers**: Aggressive vendor task killers (e.g. Xiaomi MIUI, Huawei, Samsung Device Care) may terminate foreground services if background usage is restricted. Users should whitelist NOVA from aggressive battery optimization.
- **Sampling Rate Restrictions**: Android throttles sensor event delivery if the application is completely in the background without an active foreground service.

---

## 15. Data Science & Machine Learning Pipeline

- **Training Dataset**: SisFall Dataset (38 participants, 19 ADLs, 15 fall categories).
- **Participant-Wise Splitting**: Strict train (65%), validation (15%), and test (20%) subject partitions preventing data leakage.
- **Champion Model**: Random Forest (50 trees, max depth 8) exported as pure JSON (`assets/ml/fall_detection_model.json`).
- **Dart Traversal**: Evaluated in pure Dart with zero native C++ or TFLite binaries.

For comprehensive details on training, features, and metrics, see [docs/DATA_SCIENCE.md](docs/DATA_SCIENCE.md).

---

## 16. Smartwatch Health Monitoring (Future Scope)

Smartwatch-based heart-rate and blood-pressure monitoring is explicitly reserved for **Future Scope**:
- The current production release does **not** acquire physiological measurements.
- Operational decisions rely strictly on accelerometer, gyroscope, and GPS location history.
- The smartwatch card in the UI is explicitly labeled **FUTURE SCOPE**.
- Fabricated vital signs are completely removed from operational safety decision paths.

---

## 17. Known Limitations

1. **Cloud Sync**: Authentication and incident records are persisted locally using `SharedPreferences`. Real-time multi-device cloud synchronization requires future backend integration.
2. **Push Notifications**: Remote push notifications (FCM) are not active; alerts use native local Android notifications.
3. **SMS Confirmation**: Opening the SMS composer hands control to the native carrier messaging application; delivery confirmation depends on cellular network status.

---

## 18. Troubleshooting Guide

### 1. `cmdline-tools component is missing` or `Android license status unknown`
- Open Android Studio -> SDK Manager -> SDK Tools -> Check "Android SDK Command-line Tools (latest)" -> Apply.
- Run `flutter doctor --android-licenses` and accept licenses.

### 2. Location permissions not granted
- Navigate to Android Device Settings -> Apps -> NOVA -> Permissions -> Location -> Select "Allow all the time" or "Allow only while using the app".

### 3. Sensor unavailable on emulator
- Running in standard desktop emulators may lack hardware accelerometer/gyroscope sensors. Use the Data Science Lab "Test Synthetic Fall Event" button or test on physical hardware.

---

## 19. License Decision Notice

*A formal open-source or proprietary software license has not yet been selected by the repository owner. Until a license is explicitly selected, all rights are reserved. Do not distribute without authorization.*
