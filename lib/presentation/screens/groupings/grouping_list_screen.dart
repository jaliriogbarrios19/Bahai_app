import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/grouping_providers.dart';

class GroupingListScreen extends ConsumerWidget {
  const GroupingListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupingsAsync = ref.watch(groupingListProvider);
    final selectedId = ref.watch(selectedGroupingIdProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Agrupaciones'),
      ),
      body: groupingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (groupings) {
          if (groupings.isEmpty) {
            return _EmptyState(theme: theme);
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ...groupings.map((g) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                        child: Icon(Icons.groups, color: theme.colorScheme.primary),
                      ),
                      title: Text(g.name),
                      subtitle: g.description != null ? Text(g.description!) : null,
                      trailing: selectedId == g.id
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : const Icon(Icons.chevron_right),
                      onTap: () {
                        ref.read(selectedGroupingIdProvider.notifier).state = g.id;
                        context.go('/activities');
                      },
                    ),
                  )),
              const SizedBox(height: 24),
              _ActionButtons(theme: theme),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final ThemeData theme;
  const _EmptyState({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.groups_outlined, size: 80, color: theme.colorScheme.primary.withValues(alpha: 0.3)),
            const SizedBox(height: 24),
            Text('Sin agrupaciones', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text('Crea una agrupación o únete a una existente.',
                style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: 32),
            _ActionButtons(theme: theme),
          ],
        ),
      ),
    );
  }
}

class _ActionButtons extends StatelessWidget {
  final ThemeData theme;
  const _ActionButtons({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: () => context.go('/groupings/create'),
          icon: const Icon(Icons.add),
          label: const Text('Crear Agrupación'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => context.go('/groupings/join'),
          icon: const Icon(Icons.link),
          label: const Text('Unirse con Código'),
        ),
      ],
    );
  }
}

