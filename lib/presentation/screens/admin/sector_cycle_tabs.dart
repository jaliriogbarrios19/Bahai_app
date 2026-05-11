import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../domain/entities/grouping.dart';

class SectorTab extends StatelessWidget {
  final Grouping grouping;
  final Future<void> Function(Grouping) onSave;

  const SectorTab({super.key, required this.grouping, required this.onSave});

  void _showDialog(BuildContext context, {Sector? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final descController = TextEditingController(text: existing?.description ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing != null ? 'Editar Sector' : 'Nuevo Sector'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej: Norte'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descController,
              decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) return;
              final updated = List<Sector>.from(grouping.sectors);
              if (existing != null) {
                final idx = updated.indexWhere((s) => s.id == existing.id);
                if (idx != -1) {
                  updated[idx] = existing.copyWith(
                    name: name,
                    description:
                        descController.text.trim().isNotEmpty ? descController.text.trim() : null,
                  );
                }
              } else {
                updated.add(Sector(
                  id: const Uuid().v4(),
                  name: name,
                  description:
                      descController.text.trim().isNotEmpty ? descController.text.trim() : null,
                ));
              }
              onSave(grouping.copyWith(sectors: updated));
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sectors = grouping.sectors;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showDialog(context),
        child: const Icon(Icons.add),
      ),
      body: sectors.isEmpty
          ? const Center(child: Text('Sin sectores definidos'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: sectors.length,
              itemBuilder: (context, index) {
                final s = sectors[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(child: Text(s.name[0].toUpperCase())),
                    title: Text(s.name),
                    subtitle: s.description != null ? Text(s.description!) : null,
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'edit') _showDialog(context, existing: s);
                        if (v == 'delete') {
                          final updated = List<Sector>.from(sectors)..removeAt(index);
                          onSave(grouping.copyWith(sectors: updated));
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Editar')),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Eliminar', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class CycleTab extends StatelessWidget {
  final Grouping grouping;
  final Future<void> Function(Grouping) onSave;

  const CycleTab({super.key, required this.grouping, required this.onSave});

  void _showDialog(BuildContext context, {Cycle? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    DateTime? startDate = existing?.startDate;
    DateTime? endDate = existing?.endDate;
    bool isActive = existing?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing != null ? 'Editar Ciclo' : 'Nuevo Ciclo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej: Ciclo 1'),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fecha de inicio'),
                subtitle: Text(startDate != null
                    ? '${startDate!.day}/${startDate!.month}/${startDate!.year}'
                    : 'No definida'),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: startDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) setState(() => startDate = picked);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fecha de fin'),
                subtitle: Text(endDate != null
                    ? '${endDate!.day}/${endDate!.month}/${endDate!.year}'
                    : 'No definida'),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: endDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) setState(() => endDate = picked);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Activo'),
                value: isActive,
                onChanged: (v) => setState(() => isActive = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                final updated = List<Cycle>.from(grouping.cycles);
                if (existing != null) {
                  final idx = updated.indexWhere((c) => c.id == existing.id);
                  if (idx != -1) {
                    updated[idx] = existing.copyWith(
                        name: name, startDate: startDate, endDate: endDate, isActive: isActive);
                  }
                } else {
                  updated.add(Cycle(
                    id: const Uuid().v4(),
                    name: name,
                    startDate: startDate,
                    endDate: endDate,
                    isActive: isActive,
                  ));
                }
                onSave(grouping.copyWith(cycles: updated));
                Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cycles = grouping.cycles;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showDialog(context),
        child: const Icon(Icons.add),
      ),
      body: cycles.isEmpty
          ? const Center(child: Text('Sin ciclos definidos'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: cycles.length,
              itemBuilder: (context, index) {
                final c = cycles[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C'),
                    ),
                    title: Text(c.name),
                    subtitle: Text(c.isActive ? 'Activo' : 'Inactivo'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'edit') _showDialog(context, existing: c);
                        if (v == 'delete') {
                          final updated = List<Cycle>.from(cycles)..removeAt(index);
                          onSave(grouping.copyWith(cycles: updated));
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Editar')),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Eliminar', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
