class EnvConfig {
  // Firebase Web
  static const String firebaseWebApiKey = String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const String firebaseWebAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const String firebaseWebMessagingSenderId = String.fromEnvironment('FIREBASE_WEB_MESSAGING_SENDER_ID');
  static const String firebaseWebProjectId = String.fromEnvironment('FIREBASE_WEB_PROJECT_ID');
  static const String firebaseWebAuthDomain = String.fromEnvironment('FIREBASE_WEB_AUTH_DOMAIN');
  static const String firebaseWebStorageBucket = String.fromEnvironment('FIREBASE_WEB_STORAGE_BUCKET');

  // Firebase Android
  static const String firebaseAndroidApiKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
  static const String firebaseAndroidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const String firebaseAndroidMessagingSenderId = String.fromEnvironment('FIREBASE_ANDROID_MESSAGING_SENDER_ID');
  static const String firebaseAndroidProjectId = String.fromEnvironment('FIREBASE_ANDROID_PROJECT_ID');
  static const String firebaseAndroidStorageBucket = String.fromEnvironment('FIREBASE_ANDROID_STORAGE_BUCKET');

  // Groq
  static const String groqApiKey = String.fromEnvironment('GROQ_API_KEY');
}
