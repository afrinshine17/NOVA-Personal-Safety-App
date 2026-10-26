class AppStrings {
  AppStrings._();

  // App Metadata
  static const String appName = 'NOVA';
  static const String appFullName =
      'NOVA — Personal Safety and Emergency Response System';

  // Auth Strings
  static const String loginTitle = 'Welcome Back';
  static const String loginSubtitle =
      'Sign in to access your personal safety dashboard';
  static const String signupTitle = 'Create Safety Profile';
  static const String signupSubtitle =
      'Set up your credentials and emergency connections';
  static const String forgotPasswordTitle = 'Reset Password';
  static const String forgotPasswordSubtitle =
      'Enter your email address to receive recovery instructions';

  // Field Labels
  static const String fieldName = 'Full Name';
  static const String fieldEmail = 'Email Address';
  static const String fieldPhone = 'Phone Number';
  static const String fieldPassword = 'Password';
  static const String fieldConfirmPassword = 'Confirm Password';
  static const String fieldRelationship = 'Relationship';

  // Navigation Items
  static const String navHome = 'Home';
  static const String navContacts = 'Contacts';
  static const String navActivity = 'Activity';
  static const String navSettings = 'Settings';

  // Dashboard / Sections
  static const String sectionWelcome = 'Hello,';
  static const String sectionGPS = 'GPS Coordinate Status';
  static const String sectionAIMonitor = 'AI Sensor Prediction';
  static const String sectionBattery = 'Battery Level';
  static const String sectionActivity = 'Activity Logs';
  static const String sectionEmergency = 'Emergency Contacts';

  // Dialogs & Feedback
  static const String confirmSOS = 'Confirm SOS Alert';
  static const String confirmSOSMsg =
      'Are you sure you want to trigger a silent security emergency alert? This updates your status and uploads current GPS track.';
  static const String btnCancel = 'Cancel';
  static const String btnConfirm = 'Confirm Emergency';
  static const String alertSent =
      'Emergency SOS Alert has been successfully logged!';
}
