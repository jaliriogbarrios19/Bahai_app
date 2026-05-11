import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/app_config.dart';
import 'core/di/injection_container.dart';
import 'core/logging/app_logger.dart';
import 'data/sync/sync_engine.dart';
import 'presentation/themes/app_theme.dart';
import 'presentation/routing/app_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );

  // Initialize dependency injection
  await initializeDependencies();

  // Initialize logger
  AppLogger.init();

  // Eagerly initialize sync engine so connectivity listener starts
  sl<SyncEngine>();

  runApp(
    const ProviderScope(
      child: BahaiApp(),
    ),
  );
}

class BahaiApp extends ConsumerWidget {
  const BahaiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Servicio Bahá\'í',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}
