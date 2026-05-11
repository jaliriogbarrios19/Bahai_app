import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../providers/grouping_providers.dart';
import '../../providers/report_providers.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupingId = ref.watch(selectedGroupingIdProvider);
    final theme = Theme.of(context);

    if (groupingId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panel de Administración')),
        body: const Center(child: Text('Selecciona una agrupación')),
      );
    }

    final reportAsync = ref.watch(reportProvider((groupingId: groupingId, sector: null, cycle: null)));
    final recentAsync = ref.watch(recentActivitiesProvider(groupingId));
    final grouping = ref.watch(groupingListProvider).valueOrNull
        ?.where((g) => g.id == groupingId).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(grouping?.name ?? 'Admin'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(reportProvider((groupingId: groupingId, sector: null, cycle: null)));
          ref.invalidate(recentActivitiesProvider(groupingId));
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Stats cards
            reportAsync.when(
              loading: () => const SizedBox(height: 100, child: Center(child: CircularProgressIndicator())),
              error: (e, _) => Text('Error: $e'),
              data: (report) {
                if (report == null) return const Text('Sin datos');
                return SizedBox(
                  height: 110,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _StatCard(label: 'Actividades', value: '${report.totalActivities}', icon: Icons.list, theme: theme),
                      _StatCard(label: 'Hogares', value: '${report.totalHomes}', icon: Icons.home, theme: theme),
                      _StatCard(label: 'Bahá\'ís', value: '${report.totalBahais}', icon: Icons.person, theme: theme),
                      _StatCard(label: 'Simpatiz.', value: '${report.totalSympathizers}', icon: Icons.favorite, theme: theme),
                      _StatCard(label: 'Campañas', value: '${report.totalCampaigns}', icon: Icons.campaign, theme: theme),
                      _StatCard(label: 'Oraciones', value: '${report.totalPrayersHeld}', icon: Icons.auto_awesome, theme: theme),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 8),

            // Navigation cards
            _NavCard(
              icon: Icons.people, title: 'Miembros', subtitle: 'Roles y permisos',
              onTap: () => context.go('/admin/members'), theme: theme,
            ),
            _NavCard(
              icon: Icons.map, title: 'Sectores y Ciclos', subtitle: 'Administrar sectores y ciclos',
              onTap: () => context.go('/admin/sectors'), theme: theme,
            ),
            _NavCard(
              icon: Icons.bar_chart, title: 'Reportes', subtitle: 'Estadísticas por sector y ciclo',
              onTap: () => context.go('/admin/reports'), theme: theme,
            ),
            _NavCard(
              icon: Icons.attach_money, title: 'Verificar Recargas', subtitle: 'Aprobar solicitudes de recarga',
              onTap: () => context.go('/admin/topup-review'), theme: theme,
            ),
            _NavCard(
              icon: Icons.table_chart, title: 'Excel .xlsx', subtitle: 'Exportar, importar o descargar template',
              onTap: () => context.go('/admin/excel'), theme: theme,
            ),
            _NavCard(
              icon: Icons.dynamic_form, title: 'Templates de Actividad', subtitle: 'Crear y editar tipos de actividad',
              onTap: () => context.go('/admin/templates'), theme: theme,
            ),
            const SizedBox(height: 16),

            // Recent activity
            Text('Actividad reciente', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            recentAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('Error: $e'),
              data: (activities) {
                if (activities.isEmpty) return const Text('Sin actividad reciente');
                return Column(
                  children: activities.map((a) => ListTile(
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                      child: Text(
                        (a.visitedName ?? '?')[0].toUpperCase(),
                        style: TextStyle(color: theme.colorScheme.primary, fontSize: 12),
                      ),
                    ),
                    title: Text(a.visitedName ?? 'Sin nombre', style: const TextStyle(fontSize: 14)),
                    subtitle: Text(DateFormat('dd/MM/yy').format(a.date), style: const TextStyle(fontSize: 12)),
                    trailing: Text(a.sector ?? '', style: const TextStyle(fontSize: 11)),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  )).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final ThemeData theme;
  const _StatCard({required this.label, required this.value, required this.icon, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(right: 8),
      child: SizedBox(
        width: 120,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: theme.colorScheme.primary, size: 18),
              const Spacer(),
              Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final ThemeData theme;
  const _NavCard({required this.icon, required this.title, required this.subtitle, required this.onTap, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
          child: Icon(icon, color: theme.colorScheme.primary),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

