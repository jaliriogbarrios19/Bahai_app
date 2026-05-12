import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../data/billing/activity_template_repository.dart';
import '../../../../domain/entities/activity_template.dart';
import '../../providers/grouping_providers.dart';

class ActivityTemplateScreen extends ConsumerStatefulWidget {
  const ActivityTemplateScreen({super.key});

  @override
  ConsumerState<ActivityTemplateScreen> createState() => _ActivityTemplateScreenState();
}

class _ActivityTemplateScreenState extends ConsumerState<ActivityTemplateScreen> {
  List<ActivityTemplate> _templates = [];
  bool _loading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final groupingId = ref.read(selectedGroupingIdProvider);
    if (groupingId == null) return;
    setState(() => _loading = true);
    final repo = sl<ActivityTemplateRepository>();
    final list = await repo.getByGrouping(groupingId);
    if (mounted) setState(() { _templates = list; _loading = false; });
  }

  Future<void> _create() async {
    final groupingId = ref.read(selectedGroupingIdProvider);
    if (groupingId == null) return;
    final name = await _showNameDialog();
    if (name == null) return;
    final repo = sl<ActivityTemplateRepository>();
    await repo.create(ActivityTemplate(groupingId: groupingId, name: name));
    _load();
  }

  Future<String?> _showNameDialog({String? current}) async {
    final ctrl = TextEditingController(text: current ?? '');
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(current != null ? 'Renombrar' : 'Nuevo Template'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Nombre'), autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Ok')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groupingId = ref.watch(selectedGroupingIdProvider);

    if (groupingId == null) {
      return Scaffold(appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Templates'),
      ), body: const Center(child: Text('Sin agrupación')));
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Templates de Actividad'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo Template'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _templates.isEmpty
              ? Center(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.dynamic_form, size: 64, color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                    const SizedBox(height: 16),
                    Text('Sin templates', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    Text('Creá tipos de actividad personalizados', style: theme.textTheme.bodyLarge),
                  ]),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _templates.length,
                    itemBuilder: (context, i) {
                      final t = _templates[i];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Color(int.tryParse('FF${t.color.replaceFirst('#', '')}', radix: 16) ?? 0xFF2E5C4E).withValues(alpha: 0.1),
                            child: Icon(_iconFor(t.icon), color: Color(int.tryParse('FF${t.color.replaceFirst('#', '')}', radix: 16) ?? 0xFF2E5C4E)),
                          ),
                          title: Text(t.name),
                          subtitle: Text('${t.fields.length} campos'),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => context.go('/admin/templates/edit/${t.id}')),
                            IconButton(icon: const Icon(Icons.delete, size: 18, color: Colors.red), onPressed: () async { await sl<ActivityTemplateRepository>().delete(t.id!); _load(); }),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

IconData _iconFor(String name) {
  switch (name) {
    case 'home': return Icons.home;
    case 'group': return Icons.groups;
    case 'book': return Icons.book;
    case 'school': return Icons.school;
    case 'music_note': return Icons.music_note;
    case 'favorite': return Icons.favorite;
    case 'star': return Icons.star;
    default: return Icons.event;
  }
}
