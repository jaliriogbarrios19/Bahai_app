import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../../core/di/injection_container.dart';
import '../../../data/audio/audio_recorder_service.dart';
import '../../../data/audio/transcription_client.dart';
import '../../../data/sync/sync_engine.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/repositories/diary_repository.dart';
import '../../providers/diary_providers.dart';

class DiaryEditorScreen extends ConsumerStatefulWidget {
  final String? entryId;
  const DiaryEditorScreen({super.key, this.entryId});

  @override
  ConsumerState<DiaryEditorScreen> createState() => _DiaryEditorScreenState();
}

class _DiaryEditorScreenState extends ConsumerState<DiaryEditorScreen> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _tagController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isPreview = false;
  bool _isSaving = false;
  String _folder = 'General';
  List<String> _tags = [];
  final _focusNode = FocusNode();

  // Audio recording state
  String? _recordingPath;
  String? _transcriptStatus;
  int _recordingDuration = 0;

  String get _statusLabel {
    switch (_transcriptStatus) {
      case 'recording': return 'Grabando...';
      case 'recorded': return 'Audio grabado (${_recordingDuration}s)';
      case 'processing': return 'Transcribiendo...';
      case 'transcribed': return 'Transcripción completada';
      case 'failed': return 'Transcripción fallida';
      default: return '';
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.entryId != null) _loadEntry();
  }

  Future<void> _loadEntry() async {
    final entry = await ref.read(diaryEntryProvider(widget.entryId!).future);
    if (entry != null && mounted) {
      _titleController.text = entry.title;
      _contentController.text = entry.content;
      _folder = entry.folderPath;
      _tags = List.from(entry.tags);
      setState(() {});
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _tagController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _insertMarkdown(String before, String after) {
    final sel = _contentController.selection;
    final text = _contentController.text;
    final selected = sel.isValid ? text.substring(sel.start, sel.end) : '';
    final start = sel.isValid ? sel.start : text.length;
    final replacement = '$before$selected$after';
    final newText = '${text.substring(0, start)}$replacement${text.substring(start + selected.length)}';
    _contentController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + before.length + selected.length),
    );
    _focusNode.requestFocus();
  }

  void _addTag() {
    final tag = _tagController.text.trim();
    if (tag.isNotEmpty && !_tags.contains(tag)) {
      setState(() { _tags.add(tag); _tagController.clear(); });
    }
  }

  Future<void> _toggleRecording() async {
    final recorder = sl<AudioRecorderService>();
    if (_recordingPath != null) {
      // Currently has a recording — stop and start new
      await recorder.stopRecording();
      setState(() { _recordingPath = null; _transcriptStatus = null; _recordingDuration = 0; });
      return;
    }
    if (_recordingPath == null && _transcriptStatus == null) {
      // Start new recording
      try {
        final path = await recorder.startRecording();
        setState(() { _recordingPath = path; _transcriptStatus = 'recording'; });
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _stopRecording() async {
    final recorder = sl<AudioRecorderService>();
    try {
      final result = await recorder.stopRecording();
      setState(() {
        _recordingPath = result.path;
        _recordingDuration = result.durationSeconds;
        _transcriptStatus = 'recorded';
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _playAudio() async {
    if (_recordingPath == null) return;
    final recorder = sl<AudioRecorderService>();
    try {
      await recorder.playAudio(_recordingPath!);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _transcribeAudio() async {
    if (_recordingPath == null) return;
    setState(() => _transcriptStatus = 'processing');
    try {
      final client = sl<TranscriptionClient>();
      final recorder = sl<AudioRecorderService>();
      await recorder.stopPlayback();
      // Use default provider — in production, pick from user's configured API keys
      final transcript = await client.processAudio(
        filePath: _recordingPath!,
        userId: 'user',
        provider: 'deepgram',
        apiKeyId: '',
      );
      if (transcript.isNotEmpty) {
        final existing = _contentController.text;
        _contentController.text = existing.isEmpty ? transcript : '$existing\n\n---\n## Transcripción\n\n$transcript';
      }
      setState(() => _transcriptStatus = transcript.isNotEmpty ? 'transcribed' : 'failed');
    } catch (e) {
      setState(() => _transcriptStatus = 'failed');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Transcripción falló: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final repo = sl<DiaryRepository>();
      final localId = widget.entryId ?? const Uuid().v4();
      final entry = DiaryEntry(
        id: widget.entryId,
        localId: localId,
        userId: '', // set by repo
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        folderPath: _folder,
        tags: _tags,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final saved = widget.entryId != null
          ? await repo.updateEntry(entry)
          : await repo.createEntry(entry);

      final sync = sl<SyncEngine>();
      await sync.enqueueOperation(
        entityType: 'diary_entry',
        entityLocalId: saved.localId ?? localId,
        operation: widget.entryId != null ? 'update' : 'create',
      );

      if (mounted) {
        ref.invalidate(diaryEntriesProvider);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Entrada guardada')));
        context.pop();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foldersAsync = ref.watch(diaryFolderProvider);
    final templatesAsync = ref.watch(diaryTemplatesProvider);
    final isEditing = widget.entryId != null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(isEditing ? 'Editar Entrada' : 'Nueva Entrada'),
        actions: [
          if (_transcriptStatus == 'recording')
            TextButton.icon(
              icon: const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              label: const Text('Detener'),
              onPressed: _stopRecording,
            )
          else if (_transcriptStatus == 'recorded')
            IconButton(
              icon: const Icon(Icons.play_circle),
              tooltip: 'Reproducir',
              onPressed: _playAudio,
            )
          else if (_transcriptStatus == 'processing')
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            IconButton(
              icon: Icon(_recordingPath != null ? Icons.mic_off : Icons.mic),
              tooltip: _recordingPath != null ? 'Grabar de nuevo' : 'Grabar audio',
              onPressed: _toggleRecording,
            ),
          if (!isEditing)
            PopupMenuButton<DiaryTemplate>(
              icon: const Icon(Icons.description_outlined),
              tooltip: 'Plantillas',
              onSelected: (t) => _contentController.text = t.contentTemplate,
              itemBuilder: (_) => [
                const PopupMenuItem(value: null, enabled: false,
                  child: Text('Plantillas', style: TextStyle(fontWeight: FontWeight.bold))),
                ...(templatesAsync.valueOrNull ?? []).map((t) => PopupMenuItem(
                  value: t, child: ListTile(title: Text(t.name), subtitle: t.description != null ? Text(t.description!) : null, dense: true))),
              ],
            ),
          TextButton(
            onPressed: _isSaving ? null : _handleSave,
            child: _isSaving
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Guardar'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            // Toolbar
            Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                border: Border(bottom: BorderSide(color: theme.dividerColor)),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    _ToolbarBtn(icon: Icons.format_bold, onTap: () => _insertMarkdown('**', '**')),
                    _ToolbarBtn(icon: Icons.format_italic, onTap: () => _insertMarkdown('*', '*')),
                    _ToolbarBtn(icon: Icons.title, onTap: () => _insertMarkdown('## ', '')),
                    _ToolbarBtn(icon: Icons.format_list_bulleted, onTap: () => _insertMarkdown('- ', '')),
                    _ToolbarBtn(icon: Icons.format_list_numbered, onTap: () => _insertMarkdown('1. ', '')),
                    _ToolbarBtn(icon: Icons.link, onTap: () => _insertMarkdown('[', '](url)')),
                    _ToolbarBtn(icon: Icons.horizontal_rule, onTap: () => _insertMarkdown('\n---\n', '')),
                    const SizedBox(width: 8),
                    const VerticalDivider(),
                    IconButton(
                      icon: Icon(_isPreview ? Icons.edit : Icons.visibility),
                      tooltip: _isPreview ? 'Editar' : 'Vista previa',
                      onPressed: () => setState(() => _isPreview = !_isPreview),
                      style: IconButton.styleFrom(
                        backgroundColor: _isPreview ? theme.colorScheme.primary.withValues(alpha: 0.1) : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Recording status
            if (_transcriptStatus != null && _transcriptStatus != 'recording')
              Container(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      _transcriptStatus == 'transcribed' ? Icons.check_circle : Icons.info,
                      size: 16, color: _transcriptStatus == 'transcribed' ? Colors.green : Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _statusLabel,
                      style: theme.textTheme.bodySmall,
                    ),
                    const Spacer(),
                    if (_transcriptStatus == 'recorded')
                      TextButton.icon(
                        icon: const Icon(Icons.auto_awesome, size: 16),
                        label: const Text('Transcribir'),
                        onPressed: _transcribeAudio,
                        style: TextButton.styleFrom(foregroundColor: theme.colorScheme.primary, padding: const EdgeInsets.symmetric(horizontal: 8), visualDensity: VisualDensity.compact),
                      ),
                    if (_transcriptStatus == 'transcribed')
                      TextButton.icon(
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Retry'),
                        onPressed: _transcribeAudio,
                        style: TextButton.styleFrom(foregroundColor: theme.colorScheme.primary, padding: const EdgeInsets.symmetric(horizontal: 8), visualDensity: VisualDensity.compact),
                      ),
                  ],
                ),
              ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Título', hintText: 'Título de la entrada...',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa un título' : null,
                  ),
                  const SizedBox(height: 12),

                  // Folder + Tags row
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _folder,
                          decoration: const InputDecoration(labelText: 'Carpeta', isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                          items: (foldersAsync.valueOrNull ?? ['General']).map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                          onChanged: (v) => setState(() => _folder = v!),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _tagController,
                          decoration: InputDecoration(
                            labelText: 'Etiqueta',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            suffixIcon: IconButton(icon: const Icon(Icons.add_circle, size: 18), onPressed: _addTag),
                          ),
                          onFieldSubmitted: (_) => _addTag(),
                        ),
                      ),
                    ],
                  ),
                  if (_tags.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 4,
                        children: _tags.map((t) => Chip(
                          label: Text(t, style: const TextStyle(fontSize: 12)),
                          deleteIcon: const Icon(Icons.close, size: 14),
                          onDeleted: () => setState(() => _tags.remove(t)),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        )).toList(),
                      ),
                    ),
                  const SizedBox(height: 12),

                  // Content area
                  if (_isPreview)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: theme.dividerColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_contentController.text.isNotEmpty ? _contentController.text : 'Sin contenido'),
                    )
                  else
                    TextFormField(
                      controller: _contentController,
                      focusNode: _focusNode,
                      maxLines: null,
                      minLines: 12,
                      decoration: const InputDecoration(
                        hintText: 'Escribe en Markdown...',
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _ToolbarBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 18),
      onPressed: onTap,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      style: IconButton.styleFrom(padding: EdgeInsets.zero),
    );
  }
}

