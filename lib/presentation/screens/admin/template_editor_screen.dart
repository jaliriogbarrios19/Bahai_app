import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../data/billing/activity_template_repository.dart';
import '../../../../domain/entities/activity_template.dart';

class TemplateEditorScreen extends ConsumerStatefulWidget {
  final String templateId;
  const TemplateEditorScreen({super.key, required this.templateId});

  @override
  ConsumerState<TemplateEditorScreen> createState() => _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends ConsumerState<TemplateEditorScreen> {
  final _nameCtrl = TextEditingController();
  String _color = '#2E5C4E';
  String _icon = 'event';
  List<TemplateField> _fields = [];
  ActivityTemplate? _template;
  bool _loading = true;

  static const _colors = ['#2E5C4E', '#D4A843', '#3A7CA5', '#C27D7D', '#5C4E7E', '#A5435C'];
  static const _icons = ['event', 'home', 'groups', 'book', 'school', 'music_note', 'favorite', 'star', 'campaign', 'auto_awesome'];

  @override
  void initState() { super.initState(); _loadTemplate(); }

  Future<void> _loadTemplate() async {
    final repo = sl<ActivityTemplateRepository>();
    final list = await repo.getByGrouping('');
    setState(() { _template = null; _loading = false; });
  }

  @override
  void dispose() { _nameCtrl.dispose(); super.dispose(); }

  void _addField() => _showFieldDialog();
  void _editField(int i) => _showFieldDialog(index: i);
  void _removeField(int i) => setState(() => _fields.removeAt(i));

  Future<void> _showFieldDialog({int? index}) async {
    final existing = index != null && index < _fields.length ? _fields[index] : null;
    final keyCtrl = TextEditingController(text: existing?.key ?? '');
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    String type = existing?.type ?? 'text';
    bool required = existing?.required ?? false;

    final result = await showDialog<TemplateField>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing != null ? 'Editar Campo' : 'Nuevo Campo'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: keyCtrl, decoration: const InputDecoration(labelText: 'Key', hintText: 'ej: cant_ninos')),
            TextField(controller: labelCtrl, decoration: const InputDecoration(labelText: 'Etiqueta', hintText: 'ej: Cantidad de Niños')),
            DropdownButtonFormField<String>(initialValue: type, decoration: const InputDecoration(labelText: 'Tipo'),
              items: const [
                DropdownMenuItem(value: 'text', child: Text('Texto')),
                DropdownMenuItem(value: 'longtext', child: Text('Texto largo')),
                DropdownMenuItem(value: 'int', child: Text('Número entero')),
                DropdownMenuItem(value: 'boolean', child: Text('Sí/No')),
                DropdownMenuItem(value: 'date', child: Text('Fecha')),
                DropdownMenuItem(value: 'select', child: Text('Selección')),
              ], onChanged: (v) => setDlg(() => type = v!),
            ),
            SwitchListTile(title: const Text('Obligatorio'), value: required, onChanged: (v) => setDlg(() => required = v), dense: true, contentPadding: EdgeInsets.zero),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(onPressed: () {
              if (keyCtrl.text.trim().isEmpty || labelCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, TemplateField(key: keyCtrl.text.trim(), label: labelCtrl.text.trim(), type: type, required: required, position: existing?.position ?? _fields.length));
            }, child: const Text('Ok')),
          ],
        ),
      ),
    );
    if (result != null) setState(() { if (index != null) { _fields[index] = result; } else { _fields.add(result); } });
  }

  Future<void> _save() async {
    if (_template == null) return;
    _template = _template!.copyWith(fields: _fields, name: _nameCtrl.text.trim(), color: _color, icon: _icon);
    await sl<ActivityTemplateRepository>().update(_template!);
    if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Template guardado'))); Navigator.pop(context); }
  }

  List<Widget> _buildColorPickers() => _colors.map((c) => GestureDetector(
    onTap: () => setState(() => _color = c),
    child: CircleAvatar(
      radius: 16,
      backgroundColor: Color(int.tryParse('FF${c.replaceFirst('#', '')}', radix: 16) ?? 0xFF2E5C4E),
      child: _color == c ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
    ),
  )).toList();

  List<Widget> _buildIconPickers(ThemeData theme) => _icons.map((ic) {
    final selected = _icon == ic;
    return GestureDetector(
      onTap: () => setState(() => _icon = ic),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.primary.withValues(alpha: 0.1) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(_iconFor(ic), color: selected ? theme.colorScheme.primary : theme.colorScheme.onSurface),
      ),
    );
  }).toList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) return Scaffold(appBar: AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: const Text('Editor'),
    ), body: const Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(_template?.name ?? 'Template'),
        actions: [
        TextButton(onPressed: _save, child: const Text('Guardar')),
      ]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Color', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: _buildColorPickers()),
          const SizedBox(height: 16),
          Text('Ícono', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: _buildIconPickers(theme)),
          const Divider(height: 24),
          Row(children: [
            Text('Campos (${_fields.length})', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const Spacer(),
            TextButton.icon(onPressed: _addField, icon: const Icon(Icons.add, size: 16), label: const Text('Agregar')),
          ]),
          if (_fields.isEmpty) Padding(
            padding: const EdgeInsets.all(16),
            child: Text('No hay campos aún. Agregá uno para empezar.', style: theme.textTheme.bodyMedium),
          ),
          ..._fields.asMap().entries.map((e) {
            final i = e.key;
            final f = e.value;
            return Card(
              margin: const EdgeInsets.only(bottom: 4),
              child: ListTile(
                leading: Icon(_typeIcon(f.type), color: theme.colorScheme.primary, size: 20),
                title: Text(f.label, style: const TextStyle(fontSize: 14)),
                subtitle: Text('${f.type}${f.required ? ' · obligatorio' : ''}', style: const TextStyle(fontSize: 11)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (f.required) const Icon(Icons.star, size: 14, color: Colors.orange),
                  IconButton(icon: const Icon(Icons.edit, size: 16), onPressed: () => _editField(i)),
                  IconButton(icon: const Icon(Icons.close, size: 16, color: Colors.red), onPressed: () => _removeField(i)),
                ]),
                onTap: () => _editField(i),
              ),
            );
          }),
        ],
      ),
    );
  }
}

IconData _typeIcon(String t) {
  switch (t) {
    case 'text': case 'longtext': return Icons.text_fields;
    case 'int': case 'float': return Icons.pin;
    case 'boolean': return Icons.toggle_on;
    case 'date': return Icons.calendar_today;
    case 'select': return Icons.arrow_drop_down_circle;
    default: return Icons.text_fields;
  }
}

IconData _iconFor(String name) {
  switch (name) {
    case 'home': return Icons.home;
    case 'groups': return Icons.groups;
    case 'book': return Icons.book;
    case 'school': return Icons.school;
    case 'music_note': return Icons.music_note;
    case 'favorite': return Icons.favorite;
    case 'star': return Icons.star;
    case 'campaign': return Icons.campaign;
    case 'auto_awesome': return Icons.auto_awesome;
    default: return Icons.event;
  }
}
