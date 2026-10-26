# Android Setup & Platform Configuration Guide

## 1. Prerequisites & Toolchain

- **Android SDK Version**:
  - `compileSdk`: 36 (Android 15)
  - `targetSdk`: 36
  - `minSdk`: 21 (Android 5.0 Lollipop)
  - Runtime features: API 26+ for Notification Channels, API 31+ for SmsManager, API 34+ for Special Use Foreground Services.
- **Java Development Kit (JDK)**: OpenJDK 17 or Oracle JDK 17 (JVM target: 17).
- **Kotlin Version**: 2.2.20 (configured in `settings.gradle.kts`).
- **Android Gradle Plugin (AGP)**: 8.11.1.
- **Gradle Version**: 9.0.0 (`gradle/wrapper/gradle-wrapper.properties`).

---

## 2. Manifest Permissions & Explanations

Configured in `android/app/src/main/AndroidManifest.xml`:

| Permission | Purpose |
| :--- | :--- |
| `android.permission.INTERNET` | Downloading OpenStreetMap tiles and reverse geocoding |
| `android.permission.ACCESS_FINE_LOCATION` | Real-time GPS coordinate acquisition for emergency dispatch |
| `android.permission.ACCESS_COARSE_LOCATION` | Approximate location fallback when GPS is restricted |
| `android.permission.POST_NOTIFICATIONS` | Android 13+ runtime notification display for fall alerts and monitoring |
| `android.permission.READ_CONTACTS` | Device contact selection for Emergency Circle |
| `android.permission.SEND_SMS` | Direct background SMS emergency dispatch (optional) |
| `android.permission.FOREGROUND_SERVICE` | Android 9+ foreground service execution |
| `android.permission.FOREGROUND_SERVICE_LOCATION`| Continuous location updates during background monitoring |
| `android.permission.FOREGROUND_SERVICE_SPECIAL_USE`| Android 14+ autonomous sensor fall monitoring |
| `android.permission.WAKE_LOCK` | CPU wake lock to ensure sensor processing while device is locked |

### 2.1 Android 14+ Special Use Declaration
```xml
<service
    android:name=".NovaMonitoringService"
    android:enabled="true"
    android:exported="false"
    android:foregroundServiceType="specialUse|location">
    <property
        android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
        android:value="Emergency fall detection and stationary location monitoring for personal safety" />
</service>
```

---

## 3. Google Maps API Configuration & Safe Fallback

To enable Google Maps, replace the placeholder in `android/app/src/main/AndroidManifest.xml` with your own key before building. Do not commit a working key: client-side keys can be extracted from an APK. In Google Cloud Console, restrict the key to the **Maps SDK for Android**, the application ID (`com.example.nova`), and the SHA-1 fingerprint(s) for the signing certificate(s) used by this app. Debug and release builds may need different keys or allowed fingerprints. In Android Studio, run the Gradle `signingReport` task to identify the fingerprints.

The committed manifest entry is only a placeholder:
```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="YOUR_GOOGLE_MAPS_API_KEY" />
```

If a real key has already been shared publicly, rotate it in Google Cloud Console and remove or disable the exposed key after updating its consumers.

### Safe Fallback Mechanism
NOVA does not require a paid or active Google Maps API key to function:
1. **OpenStreetMap**: If Google Maps is inactive or offline, the user can toggle to OpenStreetMap (`flutter_map`) which renders free, cached raster tiles.
2. **Mathematical Radar**: If all network access is lost, NOVA renders an animated local radar sweep displaying coordinates and bearing mathematically without crashing.

---

## 4. Emergency SMS Dispatch Workflow

NOVA implements a two-tier SMS architecture:

```
[SOS Trigger / Fall Alert Confirmed]
              │
              ▼
    [Editable SMS Dialog]
  (Recipient checkboxes, prefilled
   GPS coords & custom message)
              │
              ├──► Direct SMS (Requires runtime SEND_SMS permission)
              │    Uses Android SmsManager (API 31+ getSystemService)
              │
              └──► Native Messages Composer (Default, Zero-permission)
                   Opens native SMS app with Intent.ACTION_SENDTO (smsto:)
                   User reviews and presses "Send" in their trusted SMS app
```

---

## 5. Local Setup & Building

1. Ensure an Android device or emulator is connected:
   ```bash
   flutter devices
   ```
2. Build debug APK:
   ```bash
   flutter build apk --debug
   ```
   Output: `build/app/outputs/flutter-apk/app-debug.apk`
