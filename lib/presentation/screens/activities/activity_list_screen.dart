import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../providers/activity_providers.dart';
import '../../providers/grouping_providers.dart';
import '../../../domain/entities/activity.dart';

class ActivityListScreen extends ConsumerWidget {
  const ActivityListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupingId = ref.watch(selectedGroupingIdProvider);
    if (groupingId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Actividades')),
        body: const Center(child: Text('Selecciona una agrupación primero')),
      );
    }

    final activitiesAsync = ref.watch(allActivitiesProvider(groupingId));
    final filtered = ref.watch(filteredActivitiesProvider(groupingId));
    final stats = ref.watch(activityStatsProvider(groupingId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Actividades'),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () => _showSearch(context, ref)),
          IconButton(icon: const Icon(Icons.filter_list), onPressed: () => _showFilters(context, ref, groupingId)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/activities/new'),
        icon: const Icon(Icons.add),
        label: const Text('Nueva'),
      ),
      body: activitiesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (_) {
          if (filtered.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StatsRow(stats: stats, theme: theme),
                const SizedBox(height: 32),
                Center(
                  child: Column(
                    children: [
                      Icon(Icons.groups_outlined, size: 64, color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                      const SizedBox(height: 16),
                      Text('Sin actividades', style: theme.textTheme.headlineMedium),
                    ],
                  ),
                ),
              ],
            );
          }
          final grouped = ref.watch(groupedActivitiesProvider(groupingId));
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(allActivitiesProvider(groupingId)),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StatsRow(stats: stats, theme: theme),
                const SizedBox(height: 8),
                if (filtered.length < (ref.read(allActivitiesProvider(groupingId)).valueOrNull?.length ?? 0))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('${filtered.length} de ${ref.read(allActivitiesProvider(groupingId)).valueOrNull?.length ?? 0} actividades',
                        style: theme.textTheme.bodySmall),
                  ),
                ...grouped.entries.map((entry) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(entry.key, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    ),
                    ...entry.value.map((a) => _ActivityCard(activity: a, theme: theme)),
                  ],
                )),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSearch(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buscar'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Nombre, notas o propósito...',
            prefixIcon: Icon(Icons.search),
          ),
          onSubmitted: (v) {
            ref.read(activityFilterProvider.notifier).update((s) => {...s, 'search': v.isEmpty ? null : v});
            Navigator.pop(ctx);
          },
        ),
        actions: [
          TextButton(onPressed: () {
            ref.read(activityFilterProvider.notifier).update((s) => {...s, 'search': null});
            Navigator.pop(ctx);
          }, child: const Text('Limpiar')),
        ],
      ),
    );
  }

  void _showFilters(BuildContext context, WidgetRef ref, String groupingId) {
    final filters = ref.read(activityFilterProvider);
    final grouping = ref.read(groupingListProvider).valueOrNull
        ?.where((g) => g.id == groupingId).firstOrNull;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Filtros', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            DropdownButtonFormField<String?>(
              initialValue: filters['type'],
              decoration: const InputDecoration(labelText: 'Tipo'),
              items: const [
                DropdownMenuItem(value: null, child: Text('Todos')),
                DropdownMenuItem(value: 'visit', child: Text('Visita')),
                DropdownMenuItem(value: 'community_life', child: Text('Vida Comunitaria')),
                DropdownMenuItem(value: 'campaign', child: Text('Campaña')),
                DropdownMenuItem(value: 'other', child: Text('Otra')),
              ],
              onChanged: (v) {
                ref.read(activityFilterProvider.notifier).update((s) => {...s, 'type': v});
                Navigator.pop(ctx);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: filters['sector'],
              decoration: const InputDecoration(labelText: 'Sector'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todos')),
                ...(grouping?.sectors ?? []).map((s) => DropdownMenuItem(value: s.name, child: Text(s.name))),
              ],
              onChanged: (v) {
                ref.read(activityFilterProvider.notifier).update((s) => {...s, 'sector': v});
                Navigator.pop(ctx);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: filters['cycle'],
              decoration: const InputDecoration(labelText: 'Ciclo'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todos')),
                ...(grouping?.cycles ?? []).map((c) => DropdownMenuItem(value: c.name, child: Text(c.name))),
              ],
              onChanged: (v) {
                ref.read(activityFilterProvider.notifier).update((s) => {...s, 'cycle': v});
                Navigator.pop(ctx);
              },
            ),
            const SizedBox(height: 16),
            TextButton(onPressed: () {
              ref.read(activityFilterProvider.notifier).update((s) => {
                'sector': null, 'cycle': null, 'type': null, 'search': null,
              });
              Navigator.pop(ctx);
            }, child: const Text('Limpiar filtros')),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final Map<String, int> stats;
  final ThemeData theme;
  const _StatsRow({required this.stats, required this.theme});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _StatCard(label: 'Total', value: '${stats['total']}', icon: Icons.list),
          _StatCard(label: 'Hogares', value: '${stats['homes']}', icon: Icons.home),
          _StatCard(label: 'Bahá\'ís', value: '${stats['bahais']}', icon: Icons.person),
          _StatCard(label: 'Simpatiz.', value: '${stats['sympathizers']}', icon: Icons.favorite),
          _StatCard(label: 'Campañas', value: '${stats['campaigns']}', icon: Icons.campaign),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _StatCard({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(right: 8),
      child: SizedBox(
        width: 120,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: theme.colorScheme.primary, size: 20),
              const Spacer(),
              Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  final Activity activity;
  final ThemeData theme;
  const _ActivityCard({required this.activity, required this.theme});

  IconData get _typeIcon {
    switch (activity.type) {
      case 'visit': return Icons.door_front_door;
      case 'community_life': return Icons.diversity_3;
      case 'campaign': return Icons.campaign;
      default: return Icons.event;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
          child: Icon(_typeIcon, color: theme.colorScheme.primary),
        ),
        title: Text(activity.visitedName ?? 'Sin nombre'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DateFormat('dd/MM/yyyy').format(activity.date)),
            Row(
              children: [
                if (activity.sector != null)
                  Chip(label: Text(activity.sector!, style: const TextStyle(fontSize: 11)),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.compact),
                if (activity.cycle != null) ...[
                  const SizedBox(width: 4),
                  Chip(label: Text(activity.cycle!, style: const TextStyle(fontSize: 11)),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.compact),
                ],
              ],
            ),
          ],
        ),
        trailing: _SyncIcon(syncStatus: activity.syncStatus),
        isThreeLine: true,
        onTap: () {
          final id = activity.id ?? activity.localId;
          if (id != null) context.go('/activities/$id');
        },
      ),
    );
  }
}

class _SyncIcon extends StatelessWidget {
  final String syncStatus;
  const _SyncIcon({required this.syncStatus});

  @override
  Widget build(BuildContext context) {
    Widget icon;
    switch (syncStatus) {
      case 'synced':
        icon = const Icon(Icons.cloud_done, size: 16, color: Colors.green);
        break;
      case 'pending':
        icon = const Icon(Icons.cloud_upload, size: 16, color: Colors.orange);
        break;
      case 'failed':
        icon = const Icon(Icons.cloud_off, size: 16, color: Colors.red);
        break;
      case 'conflict':
        icon = const Icon(Icons.cloud_sync, size: 16, color: Colors.purple);
        break;
      default:
        icon = Icon(Icons.cloud_outlined, size: 16, color: Colors.grey.shade400);
    }
    return Tooltip(message: syncStatus, child: icon);
  }
}

