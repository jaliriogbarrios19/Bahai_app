import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../../../domain/entities/activity.dart';
import '../../providers/grouping_providers.dart';
import '../../providers/report_providers.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String? _filterSector;
  String? _filterCycle;

  @override
  Widget build(BuildContext context) {
    final groupingId = ref.watch(selectedGroupingIdProvider);
    final theme = Theme.of(context);

    if (groupingId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reportes')),
        body: const Center(child: Text('Selecciona una agrupación')),
      );
    }

    final grouping = ref.watch(groupingListProvider).valueOrNull
        ?.where((g) => g.id == groupingId).firstOrNull;
    final sectors = grouping?.sectors ?? [];
    final cycles = grouping?.cycles ?? [];

    final reportAsync = ref.watch(reportProvider((
      groupingId: groupingId,
      sector: _filterSector,
      cycle: _filterCycle,
    )));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Reportes'),
        actions: [
          IconButton(icon: const Icon(Icons.file_download), tooltip: 'Exportar CSV', onPressed: () => _export(reportAsync.valueOrNull)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _filterSector,
                  decoration: const InputDecoration(labelText: 'Sector', isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todos')),
                    ...sectors.map((s) => DropdownMenuItem(value: s.name, child: Text(s.name))),
                  ],
                  onChanged: (v) => setState(() { _filterSector = v; _filterCycle = null; }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _filterCycle,
                  decoration: const InputDecoration(labelText: 'Ciclo', isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todos')),
                    ...cycles.map((c) => DropdownMenuItem(value: c.name, child: Text(c.name))),
                  ],
                  onChanged: (v) => setState(() { _filterCycle = v; _filterSector = null; }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          reportAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (report) {
              if (report == null) return const Center(child: Text('Selecciona una agrupación con datos'));
              return Column(
                children: [
                  _Card(title: 'Resumen General', theme: theme, children: [
                    _Row(label: 'Total actividades', value: '${report.totalActivities}'),
                    _Row(label: 'Hogares nuevos', value: '${report.totalHomes}'),
                    _Row(label: 'Personas visitadas', value: '${report.totalPersonsVisited}'),
                    _Row(label: 'Maestros participantes en las visitas', value: '${report.uniqueTeachers.length}'),
                    if (report.uniqueTeachers.isNotEmpty) Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(children: report.uniqueTeachers.map((t) => Padding(
                        padding: const EdgeInsets.only(right: 4, top: 2),
                        child: Chip(label: Text(t, style: const TextStyle(fontSize: 11)), materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.compact),
                      )).toList()),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  _Card(title: 'Condiciones', theme: theme, children: [
                    _Row(label: 'Bahá\'ís', value: '${report.totalBahais}'),
                    _Row(label: 'Simpatizantes', value: '${report.totalSympathizers}'),
                  ]),
                  const SizedBox(height: 12),
                  _Card(title: 'Actividad', theme: theme, children: [
                    _Row(label: 'Campañas', value: '${report.totalCampaigns}'),
                    _Row(label: 'Devocionales realizadas en las visitas', value: '${report.totalPrayersHeld}'),
                  ]),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _export(ActivityReport? report) async {
    if (report == null) return;
    final csv = 'Métrica,Valor\n'
        'Total Actividades,${report.totalActivities}\n'
        'Hogares Nuevos,${report.totalHomes}\n'
        'Bahá\'ís,${report.totalBahais}\n'
        'Simpatizantes,${report.totalSympathizers}\n'
        'Campañas,${report.totalCampaigns}\n'
        'Oraciones,${report.totalPrayersHeld}\n'
        'Personas Visitadas,${report.totalPersonsVisited}\n'
        'Maestros Participantes,${report.uniqueTeachers.length}\n';
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/reporte_${_filterSector ?? _filterCycle ?? 'general'}_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString(csv);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Exportado a: ${file.path}'), duration: const Duration(seconds: 4)),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final ThemeData theme;
  final List<Widget> children;
  const _Card({required this.title, required this.theme, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: theme.colorScheme.primary)),
            const SizedBox(height: 12),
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
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Text(value, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
