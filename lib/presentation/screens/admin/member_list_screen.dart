import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../domain/entities/grouping.dart';
import '../../../../domain/repositories/grouping_repository.dart';
import '../../providers/grouping_providers.dart';

class MemberListScreen extends ConsumerWidget {
  const MemberListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupingId = ref.watch(selectedGroupingIdProvider);
    if (groupingId == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text('Miembros'),
        ),
        body: const Center(child: Text('Selecciona una agrupación primero')),
      );
    }

    final membersAsync = ref.watch(groupMembersProvider(groupingId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Miembros'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: () => _showInviteDialog(context, ref, groupingId),
          ),
        ],
      ),
      body: membersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (members) {
          if (members.isEmpty) {
            return const Center(child: Text('Sin miembros'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: members.map((m) => _MemberTile(
              member: m,
              onTap: () => _showEditDialog(context, ref, groupingId, m),
              onRemove: () => _confirmRemove(context, ref, groupingId, m),
              theme: theme,
            )).toList(),
          );
        },
      ),
    );
  }

  void _showInviteDialog(BuildContext context, WidgetRef ref, String groupingId) {
    final emailController = TextEditingController();
    String role = 'member';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Invitar Miembro'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.email),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Rol'),
                items: const [
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  DropdownMenuItem(value: 'coordinator', child: Text('Coordinador')),
                  DropdownMenuItem(value: 'member', child: Text('Miembro')),
                ],
                onChanged: (v) => setState(() => role = v!),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                final email = emailController.text.trim();
                if (email.isEmpty) return;
                try {
                  final repo = sl<GroupingRepository>();
                  await repo.inviteMember(groupingId: groupingId, email: email, role: role);
                  ref.invalidate(groupMembersProvider(groupingId));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Invitación enviada')),
                    );
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                    );
                  }
                }
              },
              child: const Text('Invitar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(BuildContext context, WidgetRef ref, String groupingId, GroupingMember member) {
    String role = member.role;
    final permissions = Map<String, bool>.from(
      member.permissions.map((k, v) => MapEntry(k, v as bool)),
    );
    const roleOptions = ['admin', 'coordinator', 'member'];
    const permKeys = ['can_edit_activities', 'can_view_reports', 'can_manage_members', 'can_edit_sectors', 'can_export_data', 'can_use_ai'];
    const permLabels = {
      'can_edit_activities': 'Editar actividades',
      'can_view_reports': 'Ver reportes',
      'can_manage_members': 'Gestionar miembros',
      'can_edit_sectors': 'Editar sectores',
      'can_export_data': 'Exportar datos',
      'can_use_ai': 'Usar IA',
    };

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(member.displayName ?? 'Miembro'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Rol'),
                  items: roleOptions.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                  onChanged: (v) => setState(() => role = v!),
                ),
                const SizedBox(height: 16),
                Text('Permisos', style: Theme.of(ctx).textTheme.titleSmall),
                ...permKeys.map((key) => SwitchListTile(
                  title: Text(permLabels[key] ?? key),
                  value: permissions[key] ?? false,
                  onChanged: (v) => setState(() => permissions[key] = v),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                )),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                try {
                  final repo = sl<GroupingRepository>();
                  await repo.updateMember(
                    groupingId: groupingId,
                    memberId: member.id,
                    role: role,
                    permissions: permissions.map((k, v) => MapEntry(k, v as dynamic)),
                  );
                  ref.invalidate(groupMembersProvider(groupingId));
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                    );
                  }
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmRemove(BuildContext context, WidgetRef ref, String groupingId, GroupingMember member) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar miembro'),
        content: Text('¿Eliminar a ${member.displayName ?? member.email ?? "este miembro"}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              try {
                final repo = sl<GroupingRepository>();
                await repo.removeMember(groupingId: groupingId, memberId: member.id);
                ref.invalidate(groupMembersProvider(groupingId));
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  final GroupingMember member;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final ThemeData theme;

  const _MemberTile({
    required this.member,
    required this.onTap,
    required this.onRemove,
    required this.theme,
  });

  String get _roleLabel {
    switch (member.role) {
      case 'admin':
        return 'Admin';
      case 'coordinator':
        return 'Coordinador';
      default:
        return 'Miembro';
    }
  }

  Color get _roleColor {
    switch (member.role) {
      case 'admin':
        return Colors.purple;
      case 'coordinator':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _roleColor.withValues(alpha: 0.1),
          child: Icon(
            member.role == 'admin' ? Icons.shield : Icons.person,
            color: _roleColor,
          ),
        ),
        title: Text(member.displayName ?? 'Sin nombre'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (member.email != null) Text(member.email!, style: theme.textTheme.bodySmall),
            Row(
              children: [
                Chip(label: Text(_roleLabel, style: const TextStyle(fontSize: 11)), materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.compact),
                const SizedBox(width: 4),
                if (member.status == 'pending')
                  Chip(label: const Text('Pendiente', style: TextStyle(fontSize: 11)), backgroundColor: Colors.orange.withValues(alpha: 0.2)),
              ],
            ),
          ],
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          onSelected: (v) {
            if (v == 'edit') onTap();
            if (v == 'remove') onRemove();
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Editar')),
            const PopupMenuItem(value: 'remove', child: Text('Eliminar', style: TextStyle(color: Colors.red))),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

