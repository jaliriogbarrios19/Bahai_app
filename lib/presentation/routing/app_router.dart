import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../core/di/injection_container.dart';
import '../providers/grouping_providers.dart';
import '../providers/sync_status_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/activities/activity_list_screen.dart';
import '../screens/activities/activity_form_screen.dart';
import '../screens/activities/activity_detail_screen.dart';
import '../screens/diary/diary_list_screen.dart';
import '../screens/diary/diary_editor_screen.dart';
import '../screens/ai_chat/chat_screen.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/settings/api_keys_screen.dart';
import '../screens/settings/consent_screen.dart';
import '../screens/settings/top_up_screen.dart';
import '../screens/admin/top_up_review_screen.dart';
import '../screens/admin/reports_screen.dart';
import '../screens/admin/excel_screen.dart';
import '../screens/admin/activity_template_screen.dart';
import '../screens/admin/template_editor_screen.dart';
import '../screens/groupings/grouping_list_screen.dart';
import '../screens/groupings/grouping_form_screen.dart';
import '../screens/groupings/join_grouping_screen.dart';
import '../screens/admin/member_list_screen.dart';
import '../screens/admin/sector_cycle_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authRepo = sl<AuthRepository>();

  return GoRouter(
    initialLocation: '/activities',
    redirect: (context, state) {
      final isLoggedIn = authRepo.currentUser != null;
      final isAuthRoute = state.matchedLocation.startsWith('/auth');
      final isOnboardingRoute = state.matchedLocation == '/onboarding';

      if (!isLoggedIn && !isAuthRoute && !isOnboardingRoute) {
        return '/auth/login';
      }
      if (isLoggedIn && isAuthRoute) {
        return '/onboarding';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/auth/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/auth/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // ── Groupings (standalone, not in shell) ──
      GoRoute(
        path: '/groupings',
        builder: (context, state) => const GroupingListScreen(),
      ),
      GoRoute(
        path: '/groupings/create',
        builder: (context, state) => const GroupingFormScreen(),
      ),
      GoRoute(
        path: '/groupings/join',
        builder: (context, state) => const JoinGroupingScreen(),
      ),
      GoRoute(
        path: '/settings/api-keys',
        builder: (context, state) => const ApiKeysScreen(),
      ),
      GoRoute(
        path: '/settings/consent',
        builder: (context, state) => const ConsentScreen(),
      ),
      GoRoute(
        path: '/settings/topup',
        builder: (context, state) => const TopUpScreen(),
      ),

      // ── Shell (main app with bottom nav) ──
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/activities',
            builder: (context, state) => const ActivityListScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const ActivityFormScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => ActivityDetailScreen(
                  activityId: state.pathParameters['id']!,
                ),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (context, state) => ActivityFormScreen(
                  activityId: state.pathParameters['id'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/diary',
            builder: (context, state) => const DiaryListScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const DiaryEditorScreen(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (context, state) => DiaryEditorScreen(
                  entryId: state.pathParameters['id'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/chat',
            builder: (context, state) => const ChatScreen(),
          ),
          GoRoute(
            path: '/admin',
            builder: (context, state) => const AdminDashboardScreen(),
            routes: [
              GoRoute(
                path: 'members',
                builder: (context, state) => const MemberListScreen(),
              ),
              GoRoute(
                path: 'sectors',
                builder: (context, state) => const SectorCycleScreen(),
              ),
              GoRoute(
                path: 'topup-review',
                builder: (context, state) => const TopUpReviewScreen(),
              ),
              GoRoute(
                path: 'reports',
                builder: (context, state) => const ReportsScreen(),
              ),
              GoRoute(
                path: 'excel',
                builder: (context, state) => const ExcelScreen(),
              ),
              GoRoute(
                path: 'templates',
                builder: (context, state) => const ActivityTemplateScreen(),
              ),
              GoRoute(
                path: 'templates/edit/:id',
                builder: (context, state) => TemplateEditorScreen(
                  templateId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
    ],
  );
});

class AppShell extends ConsumerWidget {
  final Widget child;

  const AppShell({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);
    final groupings = ref.watch(groupingListProvider);
    final selectedId = ref.watch(selectedGroupingIdProvider);

    final groupingsList = groupings.valueOrNull ?? [];
    final selectedName = groupingsList
            .where((g) => g.id == selectedId)
            .map((g) => g.name)
            .firstOrNull ??
        'Seleccionar Agrupación';

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => context.go('/groupings'),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.groups, size: 20),
              const SizedBox(width: 8),
              Flexible(child: Text(selectedName, overflow: TextOverflow.ellipsis)),
              const Icon(Icons.arrow_drop_down, size: 20),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          _SyncStatusBar(),
          Expanded(child: child),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _calculateSelectedIndex(context),
        onDestinationSelected: (index) => _onItemTapped(index, context),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'Actividades',
          ),
          const NavigationDestination(
            icon: Icon(Icons.book_outlined),
            selectedIcon: Icon(Icons.book),
            label: 'Diario',
          ),
          const NavigationDestination(
            icon: Icon(Icons.chat_outlined),
            selectedIcon: Icon(Icons.chat),
            label: 'IA Chat',
          ),
          if (isAdmin)
            const NavigationDestination(
              icon: Icon(Icons.admin_panel_settings_outlined),
              selectedIcon: Icon(Icons.admin_panel_settings),
              label: 'Admin',
            ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }

  int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/activities')) return 0;
    if (location.startsWith('/diary')) return 1;
    if (location.startsWith('/chat')) return 2;
    if (location.startsWith('/admin')) return 3;
    if (location.startsWith('/settings')) return 4;
    return 0;
  }

  void _onItemTapped(int index, BuildContext context) {
    switch (index) {
      case 0:
        context.go('/activities');
        break;
      case 1:
        context.go('/diary');
        break;
      case 2:
        context.go('/chat');
        break;
      case 3:
        context.go('/admin');
        break;
      case 4:
        context.go('/settings');
        break;
    }
  }
}

/// Thin sync status bar shown below the app bar.
class _SyncStatusBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    if (!status.isSyncing && !status.hasFailedOperations && !status.hasPendingOperations) {
      return const SizedBox.shrink();
    }

    Color bgColor;
    IconData icon;
    String text;
    VoidCallback? onTap;

    if (status.isSyncing) {
      bgColor = Colors.blue;
      icon = Icons.sync;
      text = 'Sincronizando...';
    } else if (status.hasFailedOperations) {
      bgColor = Colors.red.shade700;
      icon = Icons.sync_problem;
      text = '${status.failedCount} error(es) de sincronización';
      onTap = () => ref.read(syncStatusProvider.notifier).retryAll();
    } else {
      bgColor = Colors.orange.shade700;
      icon = Icons.cloud_upload;
      text = '${status.pendingCount} cambio(s) pendiente(s)';
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        color: bgColor,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status.isSyncing)
              const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
            if (!status.isSyncing)
              Icon(icon, color: Colors.white, size: 14),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
            if (status.hasFailedOperations)
              const Icon(Icons.refresh, color: Colors.white, size: 16),
          ],
        ),
      ),
    );
  }
}
