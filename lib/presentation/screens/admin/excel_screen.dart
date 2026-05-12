import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/di/injection_container.dart';
import '../../../data/sheets/excel_service.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/entities/grouping.dart';
import '../../../domain/repositories/activity_repository.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../providers/grouping_providers.dart';
import '../../providers/report_providers.dart';

class ExcelScreen extends ConsumerWidget {
  const ExcelScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final groupingId = ref.watch(selectedGroupingIdProvider);
    final groupings = ref.watch(groupingListProvider).valueOrNull ?? <Grouping>[];
    final grouping = groupings.cast<Grouping?>().firstWhere(
      (g) => g?.id == groupingId, orElse: () => null);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Excel .xlsx'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Exporta e importa actividades usando archivos .xlsx.\n'
              'Ideal para llevar registro cuando la app no está disponible.',
              style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7))),
          const SizedBox(height: 24),

          _ActionCard(
            icon: Icons.download,
            title: 'Descargar Template',
            subtitle: 'Archivo .xlsx prellenado con sectores y ciclos',
            onTap: () => _downloadTemplate(context, grouping),
            theme: theme,
          ),
          _ActionCard(
            icon: Icons.upload_file,
            title: 'Exportar Actividades',
            subtitle: 'Todas las actividades de esta agrupación a .xlsx',
            onTap: () => _export(context, groupingId, grouping?.name ?? 'agrupacion'),
            theme: theme,
          ),
          _ActionCard(
            icon: Icons.file_open,
            title: 'Importar desde .xlsx',
            subtitle: 'Seleccionar archivo y crear actividades automáticamente',
            onTap: () => _import(context, ref, groupingId),
            theme: theme,
          ),
        ],
      ),
    );
  }

  Future<void> _downloadTemplate(BuildContext context, Grouping? grouping) async {
    try {
      final svc = sl<ExcelService>();
      final path = await svc.generateTemplate(
        groupingName: grouping?.name ?? 'Agrupación',
        sectors: grouping?.sectors ?? [],
        cycles: grouping?.cycles ?? [],
      );
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Template guardado en: $path'), duration: const Duration(seconds: 4)),
      );
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _export(BuildContext context, String? groupingId, String name) async {
    if (groupingId == null) return;
    try {
      final repo = sl<ActivityRepository>();
      final cloud = await repo.fetchCloudActivities(groupingId);
      final svc = sl<ExcelService>();
      final path = await svc.exportActivities(cloud, name);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exportadas ${cloud.length} actividades a: $path'), duration: const Duration(seconds: 4)),
      );
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref, String? groupingId) async {
    if (groupingId == null) return;
    try {
      final svc = sl<ExcelService>();
      final rows = await svc.importActivities();
      if (rows.isEmpty) return;

      final repo = sl<ActivityRepository>();
      final auth = sl<AuthRepository>();
      final userId = auth.currentUser?.id ?? '';
      int ok = 0;

      for (final r in rows) {
        final activity = Activity(
          localId: const Uuid().v4(),
          groupingId: groupingId,
          userId: userId,
          type: r['type'] as String? ?? 'visit',
          date: DateTime.tryParse(r['date'] as String? ?? '') ?? DateTime.now(),
          sector: r['sector'] as String?,
          cycle: r['cycle'] as String?,
          visitedName: r['visited_name'] as String?,
          condition: r['condition'] as String? ?? 'unknown',
          isNewHome: r['is_new_home'] as bool? ?? false,
          prayerHeld: r['prayer_held'] as bool? ?? false,
          isExpansionCampaign: r['is_expansion_campaign'] as bool? ?? false,
          teachers: (r['teachers'] as List?)?.cast<String>() ?? [],
          purpose: r['purpose'] as String?,
          numPersons: r['num_persons'] as int?,
          notes: r['notes'] as String?,
          createdBy: userId,
          syncStatus: 'local',
          version: 1,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await repo.saveActivityLocal(activity);
        ok++;
      }

      ref.invalidate(reportProvider);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Importadas $ok actividades correctamente')),
      );
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final ThemeData theme;
  const _ActionCard({required this.icon, required this.title, required this.subtitle, required this.onTap, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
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

