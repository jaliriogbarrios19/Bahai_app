import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import '../network/network_info.dart';
import '../connectivity/connectivity_service.dart';
import '../logging/app_logger.dart';
import '../../data/local/isar_models/isar_models.dart';
import '../../data/cloud/supabase/supabase_auth_repository.dart';
import '../../data/cloud/supabase/supabase_grouping_repository.dart';
import '../../data/cloud/supabase/supabase_activity_repository.dart';
import '../../data/cloud/supabase/supabase_diary_repository.dart';
import '../../data/cloud/api/deepseek_client.dart';
import '../../data/cloud/api/stripe_client.dart';
import '../../data/audio/audio_recorder_service.dart';
import '../../data/ai/rag_service.dart';
import '../../data/billing/top_up_repository.dart';
import '../../data/billing/activity_template_repository.dart';
import '../../data/sheets/excel_service.dart';
import '../../data/audio/transcription_client.dart';
import '../../data/local/encryption/encryption_service.dart';
import '../../data/local/diary_audio_service.dart';
import '../../data/sync/sync_engine.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/grouping_repository.dart';
import '../../domain/repositories/activity_repository.dart';
import '../../domain/repositories/diary_repository.dart';

final GetIt sl = GetIt.instance;

Future<void> initializeDependencies() async {
  // External
  final supabase = Supabase.instance.client;
  sl.registerLazySingleton<SupabaseClient>(() => supabase);

  // Isar
  final dir = await getApplicationDocumentsDirectory();
  final isar = await Isar.open(
    [ActivityLocalSchema, DiaryEntryLocalSchema, DiaryAudioLocalSchema, SyncOperationSchema],
    directory: dir.path,
  );
  sl.registerLazySingleton<Isar>(() => isar);

  // Dio
  final dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 30),
  ));
  sl.registerLazySingleton<Dio>(() => dio);

  // Core services
  sl.registerLazySingleton<ConnectivityService>(() => ConnectivityServiceImpl());
  sl.registerLazySingleton<NetworkInfo>(() => NetworkInfoImpl(sl()));
  sl.registerLazySingleton<AppLogger>(() => AppLogger());
  sl.registerLazySingleton<EncryptionService>(() => EncryptionService());
  sl.registerLazySingleton<DiaryAudioService>(() => DiaryAudioService(sl()));
  sl.registerLazySingleton<AudioRecorderService>(() => AudioRecorderService());
  sl.registerLazySingleton<TranscriptionClient>(() => TranscriptionClient(sl(), sl(), sl()));
  sl.registerLazySingleton<RagService>(() => RagService(sl(), sl()));
  sl.registerLazySingleton<TopUpRepository>(() => TopUpRepository(sl(), sl()));
  sl.registerLazySingleton<ActivityTemplateRepository>(() => ActivityTemplateRepository(sl(), sl()));
  sl.registerLazySingleton<ExcelService>(() => ExcelService(sl()));

  // Repositories
  sl.registerLazySingleton<AuthRepository>(
    () => SupabaseAuthRepository(sl(), sl()),
  );
  sl.registerLazySingleton<GroupingRepository>(
    () => SupabaseGroupingRepository(sl(), sl()),
  );
  sl.registerLazySingleton<ActivityRepository>(
    () => SupabaseActivityRepository(sl(), sl(), sl()),
  );
  sl.registerLazySingleton<DiaryRepository>(
    () => SupabaseDiaryRepository(sl(), sl(), sl(), sl(), sl()),
  );

  // External API clients
  sl.registerLazySingleton<DeepSeekClient>(() => DeepSeekClient(sl(), sl()));
  sl.registerLazySingleton<StripeClient>(() => StripeClient());

  // Sync engine
  sl.registerLazySingleton<SyncEngine>(
    () => SyncEngine(sl(), sl(), sl(), sl(), sl()),
  );
}
