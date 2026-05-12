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

  // OpenRouter / LLM
  static const String openrouterBaseUrl = 'https://openrouter.ai/api/v1';
  static const String defaultLlmModel = 'mistralai/mistral-small-3.1-24b-instruct-2503';
  static const String fallbackLlmModel = 'qwen/qwen-2.5-14b-instruct';
  static const String embeddingModel = 'mistralai/mistral-small-3.1-24b-instruct-2503';
  static const String openrouterReferer = 'https://bahai.app';

  // Pricing per 1M tokens (OpenRouter)
  static const double mistralSmallInputPrice = 0.10;
  static const double mistralSmallOutputPrice = 0.30;
  static const double qwen14bInputPrice = 0.10;
  static const double qwen14bOutputPrice = 0.15;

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
