import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../providers/diary_providers.dart';
import '../../../core/di/injection_container.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/repositories/diary_repository.dart';

class DiaryListScreen extends ConsumerStatefulWidget {
  const DiaryListScreen({super.key});

  @override
  ConsumerState<DiaryListScreen> createState() => _DiaryListScreenState();
}

class _DiaryListScreenState extends ConsumerState<DiaryListScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _handleMenuAction(String action) async {
    if (action == 'export') {
      try {
        final repo = sl<DiaryRepository>();
        final path = await repo.exportDiary(password: '');
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exportado a: $path'), duration: const Duration(seconds: 5)),
        );
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al exportar: $e'), backgroundColor: Colors.red),
        );
      }
    } else if (action == 'import') {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Importación manual pendiente. Coloca un archivo JSON en la carpeta de documentos.')),
      );
    } else if (action == 'backup_all') {
      try {
        final repo = sl<DiaryRepository>();
        final entries = await repo.getLocalEntries();
        for (final e in entries) {
          if (e.localId != null) await repo.enableCloudBackup(e.localId!);
        }
        ref.invalidate(filteredDiaryEntriesProvider);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup activado para ${entries.length} entrada(s)')),
        );
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _toggleBackup(DiaryEntry entry) async {
    try {
      final repo = sl<DiaryRepository>();
      final id = entry.localId ?? entry.id;
      if (id == null) return;
      if (entry.backupEnabled) {
        await repo.disableCloudBackup(id);
      } else {
        await repo.enableCloudBackup(id);
      }
      ref.invalidate(filteredDiaryEntriesProvider);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final folderFilter = ref.watch(diaryFolderFilterProvider);
    final entriesAsync = ref.watch(filteredDiaryEntriesProvider);
    final foldersAsync = ref.watch(diaryFolderProvider);
    final entries = entriesAsync.valueOrNull ?? [];
    final folders = foldersAsync.valueOrNull ?? ['General'];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Diario de Servicio'),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: _showSearch),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (v) => _handleMenuAction(v),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'export', child: Text('Exportar diario')),
                  const PopupMenuItem(value: 'import', child: Text('Importar')),
                  const PopupMenuItem(value: 'backup_all', child: Text('Activar backup en todas')),
                ],
              ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/diary/new'),
        icon: const Icon(Icons.edit_note),
        label: const Text('Nueva entrada'),
      ),
      body: Column(
        children: [
          if (folders.length > 1 || folderFilter != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('Todas'),
                    selected: folderFilter == null,
                    onSelected: (_) => ref.read(diaryFolderFilterProvider.notifier).state = null,
                  ),
                  const SizedBox(width: 8),
                  ...folders.map((f) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(f),
                      selected: folderFilter == f,
                      onSelected: (_) => ref.read(diaryFolderFilterProvider.notifier).state = f,
                    ),
                  )),
                ],
              ),
            ),
          Expanded(
            child: entriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (_) {
                if (entries.isEmpty) {
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const SizedBox(height: 48),
                      Center(
                        child: Column(
                          children: [
                            Icon(Icons.book_outlined, size: 64, color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                            const SizedBox(height: 16),
                            Text('Diario vacío', style: theme.textTheme.headlineMedium),
                            const SizedBox(height: 8),
                            Text('Escribe tu primera reflexión personal.', style: theme.textTheme.bodyLarge),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(filteredDiaryEntriesProvider),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(DateFormat('dd/MM/yyyy HH:mm').format(entry.createdAt ?? DateTime.now()),
                                  style: theme.textTheme.bodySmall),
                              Row(
                                children: [
                                  Chip(
                                    label: Text(entry.folderPath, style: const TextStyle(fontSize: 11)),
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  if (entry.tags.isNotEmpty) ...[
                                    const SizedBox(width: 4),
                                    ...entry.tags.take(3).map((t) => Padding(
                                      padding: const EdgeInsets.only(right: 2),
                                      child: Text('#$t', style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.primary, fontSize: 11)),
                                    )),
                                    if (entry.tags.length > 3)
                                      Text(' +${entry.tags.length - 3}', style: const TextStyle(fontSize: 11)),
                                  ],
                                ],
                              ),
                            ],
                          ),
                          onLongPress: () => _toggleBackup(entry),
                          isThreeLine: true,
                          trailing: Icon(
                            entry.backupEnabled ? Icons.cloud_done : Icons.cloud_outlined,
                            size: 16,
                            color: entry.backupEnabled ? Colors.green : Colors.grey,
                          ),
                          onTap: () => context.go('/diary/${entry.localId ?? entry.id}/edit'),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showSearch() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buscar en diario'),
        content: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Título, contenido...', prefixIcon: Icon(Icons.search)),
          onSubmitted: (v) {
            ref.invalidate(diaryEntriesProvider(v));
            Navigator.pop(ctx);
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        ],
      ),
    );
  }
}

