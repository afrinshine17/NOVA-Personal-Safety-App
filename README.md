# NOVA — Personal Safety and Emergency Response System

**An Android-focused Flutter application exploring on-device fall detection, emergency contact workflows, and location-aware safety tools.**

NOVA is a student-developed personal safety project. It combines motion-sensor processing, a local fall-detection model, location support, emergency contact management, and user-reviewed SOS messaging in one Flutter app.

> **Important:** NOVA is a prototype, not a certified safety or medical device. It cannot guarantee detection or delivery of an alert, and it does not replace emergency services. In an emergency, contact local emergency services directly.

## About the project

NOVA aims to help a user recognize a potential fall or initiate an SOS workflow, review the alert, and prepare a message for selected emergency contacts. The app can include location details when a live or last-known location is available. If location is unavailable, some screens use explicitly marked simulated coordinates for demonstration; those coordinates must not be treated as the user's actual location.

The project is designed to work largely on-device, but map tiles, Google Maps, fonts, and other platform services may use network connections. No claim is made that all app data is encrypted or that the app never transmits data.

## Features

- **Motion-based fall detection:** Uses accelerometer and gyroscope readings with a feature extractor and an on-device Random Forest model. A user-review/countdown flow is available for fall alerts. Sensor-based detection is experimental and may miss events or trigger false alarms.
- **Emergency contacts and SOS:** Manage an emergency contact list, select device contacts, and prepare an editable SOS message. The default Android workflow opens the SMS app for the user to review and send. An optional direct-send path is implemented for devices where the user grants SMS permission and cellular SMS is available.
- **Location support:** Requests foreground location access, obtains current or last-known coordinates, and supports location updates and local location-based safety workflows. Location may be unavailable, stale, approximate, or simulated.
- **Maps and fallback views:** Supports Google Maps and Flutter Map/OpenStreetMap views, with an offline radar-style visualization as a fallback. Network tile availability depends on connectivity and provider policies.
- **Background monitoring:** Includes a native Android foreground service for sensor and location-related monitoring, notifications, and a wake lock. Starting or maintaining it depends on Android rules, user settings, permissions, and device-specific battery management; uninterrupted operation is not guaranteed.
- **Local app data:** Uses SharedPreferences for local account/session and app data, plus theme/profile, activity, contact, and incident workflows.
- **Model inspection:** Includes a data-science screen and model/evaluation artifacts for exploring the prototype fall-detection model.

## Technology

- **Flutter and Dart** for the cross-platform UI and application logic.
- **Android / Kotlin** for native foreground monitoring, notifications, and SMS platform-channel integration.
- **Sensors Plus** for Flutter-side sensor streams; native Android sensor APIs are also used by the monitoring service.
- **Geolocator** for device location and **Google Maps Flutter**, **Flutter Map**, and **LatLong2** for mapping.
- **Flutter Contacts** and **Permission Handler** for device-contact and notification permission workflows.
- **SharedPreferences** for local persistence; **Provider** for application state.
- **Battery Plus** for displaying battery level.
- **Google Fonts**, **Cupertino Icons**, and **UUID** for UI and application utilities.

`FirebaseAuthService` and `FirestoreService` are legacy-named local/demo services. The project does **not** use Firebase Authentication or Firestore as a production backend.

## Architecture

The Flutter application lives in [`Nova/nova`](Nova/nova/). The main implementation areas are:

```text
Nova/nova/
├── android/            # Android manifests, Kotlin platform code, and Gradle project
├── assets/ml/          # Exported model and evaluation artifacts loaded by the app
├── docs/               # Android setup, architecture, testing, and ML documentation
├── lib/
│   ├── constants/      # App configuration, strings, and theme constants
│   ├── models/         # Contacts, incidents, locations, users, and event data
│   ├── providers/      # Provider-based app and safety state
│   ├── screens/        # Authentication, dashboard, safety, and model-inspection UI
│   ├── services/       # Sensor, model, location, SMS, notification, and local-data logic
│   ├── utils/          # Shared helpers and validation
│   └── widgets/        # Reusable controls and SOS/message workflows
├── ml/                 # Python model/data-science utilities and tests
├── test/               # Flutter unit, widget, and integration tests
├── test_data/          # Mock/demo seed data
├── pubspec.yaml        # Flutter package metadata and dependencies
└── pubspec.lock        # Resolved Dart/Flutter dependency versions
```

Native entry points include `android/app/src/main/kotlin/com/example/nova/MainActivity.kt` and `NovaMonitoringService.kt`. See the [architecture guide](Nova/nova/docs/ARCHITECTURE.md) and [source index](NOVA_SOURCE_INDEX.md) for more detail.

## Getting started

### Prerequisites

- Git and access to this private GitHub repository.
- Flutter SDK with Dart (the project declares Dart `>=3.0.0 <4.0.0`; use a current Flutter stable release).
- Android Studio or the Android SDK command-line tools, an installed Android SDK, and Android platform tools.
- An Android emulator or a USB-connected Android device with developer options enabled.
- JDK 17 for the Android Gradle build.

From PowerShell, clone the repository and enter the Flutter app directory:

```powershell
git clone https://github.com/afrinfs280617/NOVA-Personal-Safety-App.git
cd Nova/nova
flutter doctor
flutter pub get
flutter devices
flutter run
```

If you already have the repository checked out, run `cd Nova/nova` from its root before running Flutter commands. The Android project uses `android/local.properties` for machine-specific SDK/Flutter paths; Flutter/Android tooling creates or maintains it locally, and it is excluded from Git.

## Configuration

### Google Maps

The committed Android manifest contains the placeholder `YOUR_GOOGLE_MAPS_API_KEY`. A key is not needed to fetch dependencies or compile the project, but Google Maps will not work with the placeholder. To try Google Maps, create a key in Google Cloud Console, enable **Maps SDK for Android**, and restrict the key to that API, the Android application ID `com.example.nova`, and the SHA-1 certificate fingerprint(s) for the signing configurations you use. The Android Gradle `signingReport` task can show local signing fingerprints:

```powershell
cd android
.\gradlew.bat :app:signingReport
cd ..
```

For local testing, replace the manifest placeholder with your restricted key, then restore the placeholder before committing or sharing changes. The manifest is tracked source: **do not commit a working key**. Android client keys can be extracted from an APK, so restrictions are required even when the key is not committed. If a key is exposed, rotate it in Google Cloud Console and remove or disable the old key after updating its consumers.

Maps may be unavailable without a configured key; the app also includes alternate map/radar views. OpenStreetMap tile use remains subject to the [tile usage policy](https://operations.osmfoundation.org/policies/tiles).

No Firebase project or production cloud credentials are configured by this repository. Do not add secrets to source, documentation, test fixtures, or the repository history. Local environment files, Android local properties, and signing material are ignored by Git; verify `git status` before sharing changes.

## Permissions and safety

The Android manifest declares:

| Permission / capability | Why it is used |
| --- | --- |
| `INTERNET` | Network-backed map tiles and related network features |
| `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` | Current/approximate location for safety workflows and maps |
| `READ_CONTACTS` | Optional device-contact selection for the emergency contact list |
| `POST_NOTIFICATIONS` | Fall-alert and monitoring notifications on Android versions that require runtime notification permission |
| `SEND_SMS` | Optional direct SMS path; the normal SMS-app composer flow lets the user review and send without this permission |
| Foreground-service, location foreground-service, special-use foreground-service, and `WAKE_LOCK` permissions | Native monitoring service operation when enabled and permitted by Android |

Contacts, location, notification, and direct-SMS access are subject to runtime permission prompts and user/device settings. The manifest does not declare `ACCESS_BACKGROUND_LOCATION`; foreground-service location behavior is subject to Android's background-start and location rules. Android versions and manufacturers may stop or restrict background work, and battery optimization settings can affect monitoring. NOVA cannot promise uninterrupted monitoring on every device. Sensors do not require a separate Android runtime permission.

Fall detection is experimental: ordinary movement may cause false positives, and a real event may not be detected. Check any alert before acting on it. Message preparation or a reported send attempt does not guarantee delivery. Keep emergency services and other appropriate safety measures available.

## Testing and development

Run these commands from `Nova/nova`:

```powershell
flutter analyze
flutter test
```

The current project state was previously validated with **121 passing Flutter tests** and `flutter analyze` reporting no issues. Re-run the commands above to verify your local toolchain and checkout.

Android setup and test notes are in [docs/ANDROID_SETUP.md](Nova/nova/docs/ANDROID_SETUP.md) and [docs/TESTING.md](Nova/nova/docs/TESTING.md). Python model tooling and its dependencies are documented separately in [`Nova/nova/ml/README.md`](Nova/nova/ml/README.md); Python setup is not required to run the Flutter app.

## Security and privacy

- The built-in account and authentication flows are **demonstration-only**. The app uses a local mock authentication service and SharedPreferences, not a production identity provider. It is not suitable for protecting real accounts or sensitive information; do not reuse real passwords.
- Local persistence should not be assumed to be encrypted. Review the implementation and platform behavior before using real personal or emergency-contact data.
- Location, contacts, and SMS are sensitive. Grant only permissions needed for testing and use synthetic data where possible.
- Keep Maps API keys and any signing credentials out of commits. The sample manifest value is a placeholder, not a usable credential.
- This prototype has not been represented as medically validated, security audited, or suitable for emergency-service reliance.

## Project status and future work

The repository contains a working Flutter application, Android platform integration, local/demo data workflows, a sensor-based fall-detection pipeline, and unit/widget/integration tests. Some parts remain experimental or device-dependent, particularly fall-detection thresholds/model performance in real-world conditions, OEM background execution, live mapping configuration, and direct SMS behavior. The Python data/model tools support experimentation and should not be interpreted as clinical validation.

Potential future work includes real-world sensor evaluation, stronger privacy/security review, production-grade identity and backend design, additional device/Android-version testing, and clearer user controls for background monitoring and data retention. These are not claims of currently completed functionality.

## Contributing

Contributions are welcome. Please describe the problem and proposed change, keep pull requests focused, avoid including real personal data or credentials, and run `flutter analyze` and `flutter test` before submitting. See the [contribution guide](Nova/nova/CONTRIBUTING.md) for the project’s existing development guidance.

## License

No license file is present in this repository, so a license has **not yet been specified**. All rights remain with their respective owners; do not assume the project is available for reuse or redistribution until a license is added.
