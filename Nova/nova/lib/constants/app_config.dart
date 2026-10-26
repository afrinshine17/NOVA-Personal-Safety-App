/// Centralized application policy configuration and operational constants.
class AppConfig {
  AppConfig._();

  /// Maximum permitted emergency contacts per user profile
  static const int maxEmergencyContacts = 5;

  /// Maximum stored timeline logs per user
  static const int maxTimelineLogs = 100;

  /// Periodic interval for background GPS activity timeline sync
  static const Duration locationSyncInterval = Duration(seconds: 30);

  /// Periodic interval for AI diagnostic system console stream
  static const Duration consoleUpdateInterval = Duration(seconds: 5);

  /// Default demo fallback coordinates label
  static const String fallbackCoordinatesLabel = '9.5300° N, 76.5300° E';

  /// Standard application version identifier
  static const String appVersion = 'v1.0.0+1';

  // --- Stationary Location Tracking Policy (Section 5) ---
  /// Stationary period threshold before recording an idle event (initially 5 minutes)
  static const Duration idleLocationThreshold = Duration(minutes: 5);

  /// Radius threshold in meters to classify as stationary vs moving (accounting for indoor GPS noise)
  static const double stationaryDistanceMeters = 30.0;

  /// Accelerometer stillness threshold (m/s^2 deviation from gravity)
  static const double motionStillnessThreshold = 0.5;

  // --- Anomaly Detection Policy (Section 6) ---
  /// Duration beyond which stationary state is flagged as unusual during active journeys
  static const Duration activeJourneyMaxIdle = Duration(minutes: 10);

  /// Default safe zone radius in meters
  static const double defaultSafeZoneRadiusMeters = 150.0;

  // --- Fall Detection Algorithm Configuration (Section 7) ---
  /// Free-fall acceleration threshold (m/s^2, typically < 3.5 m/s^2)
  static const double fallFreeFallThreshold = 3.5;

  /// Sudden impact acceleration threshold (m/s^2, typically > 25.0 m/s^2)
  static const double fallImpactThreshold = 25.0;

  /// Gyroscope angular velocity threshold (rad/s, rapid rotation)
  static const double fallRotationalThreshold = 4.0;

  /// Post-fall inactivity observation window
  static const Duration fallInactivityWindow = Duration(seconds: 4);

  /// Post-impact inactivity acceleration tolerance (m/s^2)
  static const double fallInactivityTolerance = 1.8;

  /// Fall detection cooldown to prevent duplicate triggers
  static const Duration fallCooldown = Duration(seconds: 30);

  /// Fall confirmation alert response countdown
  static const Duration fallCountdownDuration = Duration(seconds: 15);
}
