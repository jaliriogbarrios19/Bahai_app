/// Constants used across the application.
class AppConstants {
  AppConstants._();

  // Database
  static const String localDbName = 'bahai_app_local';

  // Shared preferences keys
  static const String prefUserId = 'user_id';
  static const String prefEncryptionKey = 'encryption_key_hash';
  static const String prefLastSyncTimestamp = 'last_sync_timestamp';
  static const String prefThemeMode = 'theme_mode';
  static const String prefLanguage = 'language';

  // Activity fields (for Sheets mapping)
  static const List<String> activityColumnHeaders = [
    'Fecha',
    'Sector',
    'Ciclo',
    'Visitado',
    'Condición',
    '¿Hogar Nuevo?',
    '¿Oración?',
    '¿Campaña de Expansión?',
    'Maestros',
    'Propósito',
    'Personas Visitadas',
    'Notas',
  ];

  // Diary folder defaults
  static const String defaultDiaryFolder = 'General';
  static const List<String> defaultDiaryFolders = [
    'General',
    'Visitas',
    'Reuniones Devocionales',
    'Campañas',
    'Reflexiones',
    'Estudio Personal',
    'Servicio',
  ];

  // Roles
  static const String roleAdmin = 'admin';
  static const String roleCoordinator = 'coordinator';
  static const String roleMember = 'member';

  // Contact conditions
  static const String conditionBahai = 'bahai';
  static const String conditionSympathizer = 'sympathizer';
  static const String conditionContact = 'contact';
  static const String conditionUnknown = 'unknown';

  // Activity types
  static const String activityVisit = 'visit';
  static const String activityCommunityLife = 'community_life';
  static const String activityCampaign = 'campaign';
  static const String activityOther = 'other';

  // API providers
  static const String providerDeepgram = 'deepgram';
  static const String providerGladia = 'gladia';
  static const String providerAssemblyAI = 'assemblyai';
  static const String providerOpenRouter = 'openrouter';
}
