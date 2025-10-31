class AppConfig {
  static const String _env = String.fromEnvironment('ENVIRONMENT', defaultValue: 'production');

  // API Configuration
  static String get baseUrl {
    switch (_env) {
      case 'production':
        return 'https://fuetime.com';
      case 'staging':
        return 'https://fuetime.com';
      default:
        return 'http://10.18.225.213:5000'; // Local development server
    }
  }
  
  // WebSocket Configuration
  static String get webSocketUrl {
    switch (_env) {
      case 'production':
        return 'wss://fuetime.com/ws';
      case 'staging':
        return 'wss://fuetime.com/ws';
      default:
        return 'ws://10.181.121.213:5000/ws'; // Local development WebSocket server
    }
  }

  // App Configuration
  static bool get isProduction => _env == 'production';
  static bool get isStaging => _env == 'staging';
  static bool get isDevelopment => _env == 'development';

  // Debug Configuration
  static bool get enableDebugLogging => !isProduction;
  static bool get enableCrashReporting => true;
  static bool get enableAnalytics => !isDevelopment;

  // API Timeouts (in seconds)
  static const int connectTimeout = 30;
  static const int receiveTimeout = 30;

  // Feature Flags
  static const bool enableCallFeature = true;
  static const bool enableWalletFeature = true;
  static const bool enableChatFeature = true;

  // Third-party API Keys (should be moved to secure storage in production)
  static String get razorpayKey {
    switch (_env) {
      case 'production':
        return 'rzp_prod_key_here';
      case 'staging':
        return 'rzp_test_key_here';
      default:
        return 'rzp_test_key_here'; // Development
    }
  }

  static String get firebaseProjectId {
    switch (_env) {
      case 'production':
        return 'fuetime-prod';
      case 'staging':
        return 'fuetime-staging';
      default:
        return 'fuetime-dev';
    }
  }

  // App Store Configuration
  static const String appStoreId = 'your_app_store_id';
  static const String playStorePackageName = 'com.fuetime.app';

  // Version Configuration
  static const String minSupportedVersion = '1.0.0';
  static const String currentVersion = '1.0.0';

  // Security Configuration
  static const bool enableCertificatePinning = false; // Enable in production
  static const bool requireBiometricAuth = false; // Enable in production

  // Performance Configuration
  static const int maxImageCacheSize = 100 * 1024 * 1024; // 100MB
  static const int maxMemoryCacheSize = 50 * 1024 * 1024; // 50MB

  // Logging Configuration
  static const bool logApiRequests = false; // Disable in production
  static const bool logApiResponses = false; // Disable in production
  static const bool logSensitiveData = false; // Never enable in production

  // Feature Toggle Configuration
  static const Map<String, bool> featureFlags = {
    'enable_advanced_search': true,
    'enable_location_services': true,
    'enable_push_notifications': true,
    'enable_offline_mode': false,
    'enable_dark_mode': true,
  };
}
