import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/di/injection_container.dart';
import '../../../data/ai/rag_service.dart';
import '../../providers/diary_providers.dart';
import '../../providers/grouping_providers.dart';

class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  Map<String, bool> _folderConsent = {};
  Map<String, bool> _groupingConsent = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadConsent();
  }

  Future<void> _loadConsent() async {
    try {
      final rag = sl<RagService>();
      final supabase = sl<SupabaseClient>();
      final userId = supabase.auth.currentUser?.id ?? '';
      if (userId.isEmpty) return;

      final consent = await rag.getConsent(userId);
      final folderConsent = <String, bool>{};
      final groupingConsent = <String, bool>{};
      for (final c in consent) {
        final type = c['resource_type'] as String?;
        final id = c['resource_id'] as String?;
        final consented = c['is_consented'] as bool? ?? true;
        if (type == 'diary_folder' && id != null) folderConsent[id] = consented;
        if (type == 'grouping' && id != null) groupingConsent[id] = consented;
      }
      if (mounted) setState(() {
        _folderConsent = folderConsent;
        _groupingConsent = groupingConsent;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFolder(String folder, bool value) async {
    setState(() => _folderConsent[folder] = value);
    try {
      final rag = sl<RagService>();
      final userId = sl<SupabaseClient>().auth.currentUser?.id ?? '';
      await rag.setConsent(userId: userId, resourceType: 'diary_folder', resourceId: folder, isConsented: value);
    } catch (_) {}
  }

  Future<void> _toggleGrouping(String groupingId, bool value) async {
    setState(() => _groupingConsent[groupingId] = value);
    try {
      final rag = sl<RagService>();
      final userId = sl<SupabaseClient>().auth.currentUser?.id ?? '';
      await rag.setConsent(userId: userId, resourceType: 'grouping', resourceId: groupingId, isConsented: value);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foldersAsync = ref.watch(diaryFolderProvider);
    final groupingsAsync = ref.watch(groupingListProvider);
    final folders = foldersAsync.valueOrNull ?? [];
    final groupings = groupingsAsync.valueOrNull ?? [];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Consentimiento RAG'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Elige qué datos pueden usarse para búsqueda con IA.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7))),
                const SizedBox(height: 16),
                Text('Carpetas del Diario', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                ...folders.map((f) => SwitchListTile(
                  title: Text(f),
                  value: _folderConsent[f] ?? false,
                  onChanged: (v) => _toggleFolder(f, v),
                  dense: true,
                )),
                const Divider(height: 32),
                Text('Agrupaciones', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                if (groupings.isEmpty)
                  Text('Sin agrupaciones', style: theme.textTheme.bodySmall)
                else
                  ...groupings.map((g) => SwitchListTile(
                    title: Text(g.name),
                    value: _groupingConsent[g.id] ?? false,
                    onChanged: (v) => _toggleGrouping(g.id, v),
                    dense: true,
                  )),
              ],
            ),
    );
  }
}

