import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../core/di/injection_container.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/entities/grouping.dart';
import '../../../domain/repositories/activity_repository.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../domain/entities/activity_template.dart';
import '../../../data/billing/activity_template_repository.dart';
import '../../providers/grouping_providers.dart';
import '../../providers/activity_providers.dart';
import '../../../data/sync/sync_engine.dart';

class ActivityFormScreen extends ConsumerStatefulWidget {
  final String? activityId;

  const ActivityFormScreen({super.key, this.activityId});

  @override
  ConsumerState<ActivityFormScreen> createState() => _ActivityFormScreenState();
}

class _ActivityFormScreenState extends ConsumerState<ActivityFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dateController = TextEditingController();
  final _visitedNameController = TextEditingController();
  final _purposeController = TextEditingController();
  final _numPersonsController = TextEditingController();
  final _notesController = TextEditingController();
  final _teacherController = TextEditingController();

  String? _selectedType = 'visit';
  String? _selectedSector;
  String? _selectedCycle;
  String? _selectedCondition = 'unknown';
  bool _isNewHome = false;
  bool _prayerHeld = false;
  bool _isExpansionCampaign = false;
  final List<String> _teachers = [];
  bool _isSaving = false;

  // Template support
  List<ActivityTemplate> _templates = [];
  String? _selectedTemplateId;
  Map<String, dynamic> _customData = {};
  final Map<String, TextEditingController> _customControllers = {};

  Grouping? _currentGrouping;

  List<Widget> _dynamicFields() {
    final template = _selectedTemplateId != null
        ? _templates.where((t) => t.id == _selectedTemplateId).firstOrNull
        : null;
    if (template == null) return [];

    return template.fields.map((f) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: _renderField(f),
      );
    }).toList();
  }

  Widget _renderField(TemplateField f) {
    final val = _customData[f.key];
    if (f.isText || f.isNumber) {
      final ctrl = _customControllers[f.key] ??= TextEditingController(text: val?.toString() ?? '');
      return TextFormField(
        controller: ctrl,
        keyboardType: f.isNumber ? TextInputType.number : TextInputType.text,
        maxLines: f.type == 'longtext' ? 4 : 1,
        decoration: InputDecoration(labelText: f.labelUpper, hintText: f.placeholder),
        onChanged: (v) => _customData[f.key] = f.isNumber ? num.tryParse(v) : v,
        validator: f.required ? (v) => v == null || v.isEmpty ? '${f.labelUpper} es obligatorio' : null : null,
      );
    }
    if (f.isToggle) {
      return SwitchListTile(
        title: Text(f.labelUpper),
        value: val == true,
        onChanged: (v) => setState(() => _customData[f.key] = v),
        contentPadding: EdgeInsets.zero,
      );
    }
    if (f.isDate) {
      final dateVal = (val as String?) ?? DateTime.now().toIso8601String().split('T')[0];
      final ctrl = _customControllers[f.key] ??= TextEditingController(text: dateVal);
      return TextFormField(
        controller: ctrl,
        readOnly: true,
        decoration: InputDecoration(labelText: f.labelUpper, prefixIcon: const Icon(Icons.calendar_today)),
        onTap: () async {
          final picked = await showDatePicker(
            context: context, initialDate: DateTime.now(),
            firstDate: DateTime(2020), lastDate: DateTime.now(),
          );
          if (picked != null) {
            final s = picked.toIso8601String().split('T')[0];
            ctrl.text = s;
            _customData[f.key] = s;
          }
        },
      );
    }
    if (f.isSelect) {
      final options = f.options ?? ['Opción 1', 'Opción 2'];
      return DropdownButtonFormField<String>(
        initialValue: val?.toString(),
        decoration: InputDecoration(labelText: f.labelUpper),
        items: options.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
        onChanged: (v) => setState(() => _customData[f.key] = v),
      );
    }
    return const SizedBox();
  }

  dynamic _defaultValue(TemplateField f) {
    switch (f.type) {
      case 'boolean': return false;
      case 'int': return 0;
      case 'float': return 0.0;
      default: return '';
    }
  }

  @override
  void initState() {
    super.initState();
    _dateController.text = DateFormat('yyyy-MM-dd').format(DateTime.now());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final groupingId = ref.read(selectedGroupingIdProvider);
    if (groupingId != null) {
      final groups = ref.read(groupingListProvider).valueOrNull ?? [];
      _currentGrouping = groups.cast<Grouping?>().firstWhere(
        (g) => g?.id == groupingId,
        orElse: () => null,
      );
      _loadTemplates(groupingId);
    }
  }

  Future<void> _loadTemplates(String groupingId) async {
    final repo = sl<ActivityTemplateRepository>();
    final templates = await repo.getByGrouping(groupingId);
    if (mounted) setState(() => _templates = templates);
  }

  @override
  void dispose() {
    _dateController.dispose();
    _visitedNameController.dispose();
    _purposeController.dispose();
    _numPersonsController.dispose();
    _notesController.dispose();
    _teacherController.dispose();
    super.dispose();
  }

  List<String> get _sectorNames =>
      _currentGrouping?.sectors.map((s) => s.name).toList() ?? [];

  List<String> get _cycleNames =>
      _currentGrouping?.cycles.map((c) => c.name).toList() ?? [];

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: 'Seleccionar fecha de la visita',
    );
    if (picked != null) {
      _dateController.text = DateFormat('yyyy-MM-dd').format(picked);
    }
  }

  void _addTeacher() {
    final name = _teacherController.text.trim();
    if (name.isNotEmpty && !_teachers.contains(name)) {
      setState(() {
        _teachers.add(name);
        _teacherController.clear();
      });
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isExpansionCampaign && (_teachers.isEmpty || _numPersonsController.text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Para Campaña de Expansión, Maestros y Personas Visitadas son obligatorios'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final authRepo = sl<AuthRepository>();
      final currentUser = authRepo.currentUser;
      if (currentUser == null) throw Exception('No autenticado');
      if (_currentGrouping == null) throw Exception('Selecciona una agrupación');

      final activity = Activity(
        id: widget.activityId,
        localId: const Uuid().v4(),
        groupingId: _currentGrouping!.id,
        userId: currentUser.id,
        type: _selectedType ?? 'visit',
        date: DateTime.tryParse(_dateController.text) ?? DateTime.now(),
        cycle: _selectedCycle,
        sector: _selectedSector,
        visitedName: _visitedNameController.text.trim().isNotEmpty ? _visitedNameController.text.trim() : null,
        condition: _selectedCondition ?? 'unknown',
        isNewHome: _isNewHome,
        prayerHeld: _prayerHeld,
        isExpansionCampaign: _isExpansionCampaign,
        teachers: _teachers,
        purpose: _purposeController.text.trim().isNotEmpty ? _purposeController.text.trim() : null,
        numPersons: int.tryParse(_numPersonsController.text),
        notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
        createdBy: currentUser.id,
        syncStatus: 'local',
        version: 1,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        templateId: _selectedTemplateId,
        customData: _selectedTemplateId != null ? _customData : const {},
      );

      final repo = sl<ActivityRepository>();
      final saved = await repo.saveActivityLocal(activity);

      final syncEngine = sl<SyncEngine>();
      await syncEngine.enqueueOperation(
        entityType: 'activity',
        entityLocalId: saved.localId!,
        operation: widget.activityId != null ? 'update' : 'create',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Actividad guardada')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.activityId != null;
    final sectors = _sectorNames;
    final cycles = _cycleNames;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(isEditing ? 'Editar Actividad' : 'Nueva Actividad'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _handleSave,
            child: _isSaving
                ? const SizedBox(
                    height: 20, width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Guardar'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _SectionHeader(title: 'Datos Básicos'),

            DropdownButtonFormField<String>(
              initialValue: _selectedType,
              decoration: const InputDecoration(labelText: 'Tipo de Actividad'),
              items: const [
                DropdownMenuItem(value: 'visit', child: Text('Visita')),
                DropdownMenuItem(value: 'community_life', child: Text('Vida Comunitaria')),
                DropdownMenuItem(value: 'campaign', child: Text('Campaña')),
                DropdownMenuItem(value: 'other', child: Text('Otra')),
              ],
              onChanged: (v) => setState(() => _selectedType = v),
              validator: (v) => v == null ? 'Selecciona el tipo' : null,
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _dateController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Fecha', prefixIcon: Icon(Icons.calendar_today),
                suffixIcon: Icon(Icons.arrow_drop_down),
              ),
              onTap: _pickDate,
              validator: (v) => v == null || v.isEmpty ? 'Selecciona la fecha' : null,
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              initialValue: _selectedSector,
              decoration: const InputDecoration(labelText: 'Sector'),
              items: [
                const DropdownMenuItem<String>(value: null, child: Text('—')),
                ...sectors.map((s) => DropdownMenuItem(value: s, child: Text(s))),
              ],
              onChanged: (v) => setState(() => _selectedSector = v),
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              initialValue: _selectedCycle,
              decoration: const InputDecoration(labelText: 'Ciclo'),
              items: [
                const DropdownMenuItem<String>(value: null, child: Text('—')),
                ...cycles.map((c) => DropdownMenuItem(value: c, child: Text(c))),
              ],
              onChanged: (v) => setState(() => _selectedCycle = v),
            ),
            const SizedBox(height: 24),

            _SectionHeader(title: 'Detalles de la Visita'),

            TextFormField(
              controller: _visitedNameController,
              decoration: const InputDecoration(
                labelText: 'Nombre del Visitado / Actividad',
                hintText: 'Ej: Familia García',
              ),
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              initialValue: _selectedCondition,
              decoration: const InputDecoration(labelText: 'Condición'),
              items: const [
                DropdownMenuItem(value: 'unknown', child: Text('Desconocida')),
                DropdownMenuItem(value: 'bahai', child: Text('Bahá\'í')),
                DropdownMenuItem(value: 'sympathizer', child: Text('Simpatizante')),
                DropdownMenuItem(value: 'contact', child: Text('Contacto')),
              ],
              onChanged: (v) => setState(() => _selectedCondition = v),
            ),
            const SizedBox(height: 12),

            SwitchListTile(
              title: const Text('¿Hogar Nuevo?'),
              subtitle: const Text('Primera visita a este hogar'),
              value: _isNewHome,
              onChanged: (v) => setState(() => _isNewHome = v),
            ),
            SwitchListTile(
              title: const Text('¿Se realizó oración?'),
              value: _prayerHeld,
              onChanged: (v) => setState(() => _prayerHeld = v),
            ),
            SwitchListTile(
              title: const Text('¿Campaña de Expansión?'),
              subtitle: const Text('Actividad de campaña de enseñanza'),
              value: _isExpansionCampaign,
              onChanged: (v) => setState(() => _isExpansionCampaign = v),
            ),
            const SizedBox(height: 24),

            if (_isExpansionCampaign) ...[
              _SectionHeader(title: 'Datos de Campaña'),
              const SizedBox(height: 8),
              Text('Maestros', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              if (_teachers.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: _teachers.map((t) => Chip(
                    label: Text(t),
                    onDeleted: () => setState(() => _teachers.remove(t)),
                    deleteIcon: const Icon(Icons.close, size: 18),
                  )).toList(),
                ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _teacherController,
                      decoration: const InputDecoration(hintText: 'Nombre del maestro', isDense: true),
                      onFieldSubmitted: (_) => _addTeacher(),
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.add_circle), onPressed: _addTeacher),
                ],
              ),
              if (_isExpansionCampaign && _teachers.isEmpty)
                Text('Agrega al menos un maestro',
                    style: theme.textTheme.bodySmall?.copyWith(color: Colors.orange)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _purposeController,
                decoration: const InputDecoration(
                  labelText: 'Propósito', hintText: 'Ej: Enseñanza, Consolidación...',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _numPersonsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Personas Visitadas', hintText: 'Número de personas',
                ),
              ),
            if (_templates.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _selectedTemplateId,
                decoration: const InputDecoration(labelText: 'Template (opcional)', hintText: 'Formulario clásico'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Formulario clásico')),
                  ..._templates.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))),
                ],
                onChanged: (v) => setState(() {
                  _selectedTemplateId = v;
                  if (v != null) {
                    final t = _templates.firstWhere((x) => x.id == v);
                    _customData = {for (final f in t.fields) f.key: _customData[f.key] ?? (_defaultValue(f))};
                  }
                }),
              ),
            ],
            if (_selectedTemplateId != null) ...[
              const SizedBox(height: 16),
              _SectionHeader(title: 'Campos del Template'),
              ..._dynamicFields(),
            ],
            const SizedBox(height: 24),
            ],

            _SectionHeader(title: 'Notas'),
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(hintText: 'Observaciones adicionales...'),
              maxLines: 4,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4, height: 20,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(title, style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary, fontWeight: FontWeight.w600,
          )),
        ],
      ),
    );
  }
}
