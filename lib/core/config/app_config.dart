/// Application configuration.
/// Values are read from environment or flutter_dotenv in production.
class AppConfig {
  AppConfig._();

  // Supabase
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://your-project.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'your-anon-key',
  );

  // DeepSeek
  static const String deepseekDefaultBaseUrl = 'https://api.deepseek.com/v1';
  static const String deepseekFlashModel = 'deepseek-flash';
  static const String deepseekProModel = 'deepseek-pro';
  static const double deepseekFlashPricePer1MInput = 0.14;
  static const double deepseekFlashPricePer1MOutput = 0.28;
  static const double deepseekProPricePer1MInput = 0.55;
  static const double deepseekProPricePer1MOutput = 1.10;

  // Billing markup
  static const double billingMarkupMultiplier = 1.01;

  // Audio
  static const int maxRecordingDurationSeconds = 1800; // 30 minutes
  static const String audioFormat = 'm4a';
  static const int audioSampleRate = 44100;
  static const int audioBitRate = 64000;

  // Sync
  static const int syncRetryMaxAttempts = 5;
  static const Duration syncRetryBaseDelay = Duration(seconds: 2);
  static const Duration syncInterval = Duration(minutes: 5);

  // Google Sheets
  static const String sheetsClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: '',
  );
  static const List<String> sheetsScopes = [
    'https://www.googleapis.com/auth/spreadsheets',
    'https://www.googleapis.com/auth/drive.file',
  ];

  // Stripe
  static const String stripePublishableKey = String.fromEnvironment(
    'STRIPE_PUBLISHABLE_KEY',
    defaultValue: '',
  );

  // RAG
  static const int embeddingDimension = 1536;
  static const int defaultTopK = 10;
  static const double defaultMatchThreshold = 0.7;
  static const int maxChunkTokens = 512;
  static const int chunkOverlapTokens = 50;

  // Feature flags
  static const bool enableAnalytics = false;
  static const bool enableCrashReporting = true;
  static const bool enableDebugLogging = false;
}
