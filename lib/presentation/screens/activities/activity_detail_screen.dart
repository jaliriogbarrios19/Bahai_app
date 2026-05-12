import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/di/injection_container.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/repositories/activity_repository.dart';

class ActivityDetailScreen extends ConsumerWidget {
  final String activityId;

  const ActivityDetailScreen({super.key, required this.activityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return FutureBuilder<Activity?>(
      future: sl<ActivityRepository>().getActivity(activityId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: const Text('Actividad'),
            ),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final activity = snapshot.data;
        if (activity == null) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: const Text('Actividad'),
            ),
            body: const Center(child: Text('Actividad no encontrada')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(activity.visitedName ?? 'Actividad'),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => context.go('/activities/$activityId/edit'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _DetailCard(
                children: [
                  _Row(label: 'Tipo', value: _typeLabel(activity.type)),
                  _Row(label: 'Fecha', value: DateFormat('dd/MM/yyyy').format(activity.date)),
                  _Row(label: 'Sector', value: activity.sector ?? '—'),
                  _Row(label: 'Ciclo', value: activity.cycle ?? '—'),
                ],
              ),
              const SizedBox(height: 12),
              _DetailCard(
                title: 'Detalles',
                children: [
                  _Row(label: 'Visitado', value: activity.visitedName ?? '—'),
                  _Row(label: 'Condición', value: _conditionLabel(activity.condition)),
                  _Row(label: 'Hogar nuevo', value: activity.isNewHome ? 'Sí' : 'No'),
                  _Row(label: 'Oración', value: activity.prayerHeld ? 'Sí' : 'No'),
                  _Row(label: 'Campaña', value: activity.isExpansionCampaign ? 'Sí' : 'No'),
                  if (activity.isExpansionCampaign) ...[
                    _Row(label: 'Maestros', value: activity.teachers.join(', ') == '' ? '—' : activity.teachers.join(', ')),
                    _Row(label: 'Propósito', value: activity.purpose ?? '—'),
                    _Row(label: 'Visitados', value: activity.numPersons?.toString() ?? '—'),
                  ],
                ],
              ),
              if (activity.notes != null && activity.notes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                _DetailCard(
                  title: 'Notas',
                  children: [
                    Text(activity.notes!, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              _DetailCard(
                title: 'Sincronización',
                children: [
                  _Row(label: 'Estado', value: _syncLabel(activity.syncStatus)),
                  _Row(label: 'Versión', value: activity.version.toString()),
                ],
              ),
              const SizedBox(height: 12),
              _DetailCard(
                title: 'Auditoría',
                children: [
                  _Row(label: 'Creado', value: activity.createdAt != null
                      ? DateFormat('dd/MM/yy HH:mm').format(activity.createdAt!) : '—'),
                  _Row(label: 'Actualizado', value: activity.updatedAt != null
                      ? DateFormat('dd/MM/yy HH:mm').format(activity.updatedAt!) : '—'),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  String _typeLabel(String t) {
    switch (t) {
      case 'visit': return 'Visita';
      case 'community_life': return 'Vida Comunitaria';
      case 'campaign': return 'Campaña';
      default: return t;
    }
  }

  String _conditionLabel(String c) {
    switch (c) {
      case 'bahai': return 'Bahá\'í';
      case 'sympathizer': return 'Simpatizante';
      case 'contact': return 'Contacto';
      default: return 'Desconocida';
    }
  }

  String _syncLabel(String s) {
    switch (s) {
      case 'synced': return 'Sincronizado';
      case 'pending': return 'Pendiente';
      case 'conflict': return 'Conflicto';
      default: return 'Local';
    }
  }
}

class _DetailCard extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  const _DetailCard({this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Text(title!, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  const _Row({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            )),
          ),
          Expanded(child: Text(value, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

