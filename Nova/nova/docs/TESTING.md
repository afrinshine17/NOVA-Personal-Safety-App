# NOVA Comprehensive Testing & Quality Assurance Guide

## 1. Overview of Test Architecture

NOVA maintains an exhaustive test suite covering all tiers of the application:
- **Unit Tests (`test/unit/`)**: Pure business logic, persistence services, models, feature extraction, and ML tree traversals.
- **Widget Tests (`test/widget/`)**: UI components, buttons, form validations, dialogs, overflow prevention, and route transitions.
- **Integration Tests (`test/integration/`)**: End-to-end user journeys (registration -> contact import -> SOS -> SMS dialog).
- **Python ML Tests (`ml/test_pipeline.py`)**: Data science feature extraction, realistic sensor synthesis, and model export verification.

---

## 2. Test Execution Commands

### 2.1 Complete Flutter Test Suite
```bash
flutter test
```
*Current Suite Status: 121 Tests — 100% PASS.*

### 2.2 Individual Test Categories
```bash
# Unit Tests
flutter test test/unit/auth_test.dart
flutter test test/unit/contacts_test.dart
flutter test test/unit/emergency_sms_test.dart
flutter test test/unit/fall_detection_test.dart
flutter test test/unit/ml_pipeline_test.dart
flutter test test/unit/idle_location_anomaly_test.dart
flutter test test/unit/safety_sos_test.dart
flutter test test/unit/settings_theme_test.dart
flutter test test/unit/telemetry_test.dart
flutter test test/unit/smartwatch_future_scope_test.dart

# Widget & Regression Tests
flutter test test/widget/contacts_import_workflow_regression_test.dart
flutter test test/widget/emergency_sms_draft_dialog_test.dart
flutter test test/widget/notification_navigation_regression_test.dart
flutter test test/widget/widget_test.dart

# Integration Tests
flutter test test/integration/app_flow_test.dart
flutter test test/integration/complete_system_flow_test.dart
```

### 2.3 Python ML Pipeline Tests
```bash
python ml/test_pipeline.py
```
*Current Suite Status: 5 Tests — 100% PASS.*

---

## 3. Physical Device Verification Protocol

When testing on physical Android hardware (e.g. `Vivo/iQOO I2508` or similar):

### 3.1 Authentication & Profile Persistence
1. Launch app -> Verify startup loads demo account or prompts login.
2. Navigate to Settings -> Edit profile name and username -> Save.
3. Terminate app process (`kill`) and relaunch -> Verify modified profile persists from `SharedPreferences`.

### 3.2 Emergency Contacts & Device Import
1. Navigate to Contacts tab.
2. Tap "Add from Device Contacts" -> Grant `READ_CONTACTS` permission.
3. Select a device contact -> Verify Name and Phone are prefilled correctly.
4. Try adding a duplicate phone number -> Verify duplicate error message appears and form content is retained.
5. Verify 5-contact capacity limit enforcement.

### 3.3 Map & Radar Fallback Verification
1. Open Home view.
2. Toggle between OpenStreetMap, Google Maps, and Radar.
3. Disable WiFi and Cellular Data -> Verify Radar sweep operates smoothly without throwing unhandled exceptions.

### 3.4 SOS Trigger & SMS Drafting
1. Press and hold the SOS button or tap Confirm SOS.
2. Verify 15-second countdown timer initiates with auditory/visual feedback.
3. Tap "Review & Draft SMS" -> Verify dialog opens with emergency contacts checked and prefilled location string.
4. Tap "Open SMS App" -> Verify native Android Messages composer launches with prefilled recipient and text.
5. Cancel/return without sending -> Verify application returns to clean state without pixel overflow or crash.

### 3.5 Fall Detection & Review Flow
1. Navigate to AI Monitoring screen (Data Science Lab).
2. Tap "Test Synthetic Fall Event" -> Verify confidence score (>0.90) and immediate trigger notice.
3. Tap "Review Fall Event" -> Verify `FallEventReviewScreen` displays peak impact G-force and mini-map.
4. Tap "I'm Okay" -> Verify alert resolves and status returns to SECURE.
