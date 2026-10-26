# Changelog

All notable changes to the **NOVA — Personal Safety and Emergency Response System** project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.0.0+1] - 2026-10-26

### Added
- **On-Device Fall Detection (NOVA-FallNet v1.2.0)**:
  - 50-tree Random Forest pure JSON model traversal without native C++ / TFLite binary dependencies.
  - 10 standardized spatiotemporal and frequency-domain features extracted over 2.5s sliding windows.
  - Dedicated Data Science Lab screen with real-time model introspection, confusion matrices, and benchmark comparisons.
- **Stationary Anomaly Detection Engine**:
  - Contextual location tracking scoring stationary periods against typical duration baselines.
  - Safe-zone geofencing (home/work) and transit trip duration anomaly flagging.
- **Native Android Foreground Service (`NovaMonitoringService`)**:
  - Continuous background fall detection with low-power sensor registration (`Sensor.TYPE_ACCELEROMETER`, `Sensor.TYPE_GYROSCOPE`).
  - Partial WakeLock support with automated safety timeout.
  - Dedicated notification channels (`nova_alerts` for high-importance alarms, `nova_monitoring` for ongoing status).
- **Emergency Dispatch & SOS Management**:
  - 15-second countdown safety dialog with cancel override.
  - Editable emergency SMS drafting with prefilled GPS coordinates and direct Native Messages composer invocation (`ACTION_SENDTO`).
  - Dedicated incident lifecycle tracking (`ACTIVE`, `RESOLVED`, `CANCELLED`).
- **Emergency Circle Management**:
  - Capacity-enforced 5-contact registry with persistent SharedPreferences storage.
  - Native Android device-contact selection and import via `flutter_contacts`.
  - Duplicate detection by phone number with non-destructive form retention.
- **Location & Radar Fallback Engine**:
  - Hybrid mapping supporting OpenStreetMap (`flutter_map`) and Google Maps (`google_maps_flutter`).
  - Offline mathematical radar sweep fallback when GPS or network tiles are unavailable.
- **User Authentication & Session Management**:
  - Offline-first authentication with duplicate username/email prevention and password verification.
  - Profile editing with real-time persistence.
- **Theme & Accessibility**:
  - High-contrast emergency color palette with full light and dark mode support.
- **Wearable Architecture Scope**:
  - Dedicated Future Scope smartwatch card preserving architectural separation while excluding fabricated physiological telemetry.

### Changed
- Refined `.gitignore` rules to exclude machine-specific paths, binary APK outputs, and IDE caches.
- Standardized documentation in `docs/` covering architecture, data science pipelines, Android native configuration, and testing.
- Stabilized `test_pipeline.py` execution across arbitrary working directories.
