import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:isar/isar.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../local/encryption/encryption_service.dart';
import '../../local/isar_models/isar_models.dart';
import '../../local/diary_audio_service.dart';
import '../../../domain/repositories/diary_repository.dart';

class SupabaseDiaryRepository implements DiaryRepository {
  final SupabaseClient _supabase;
  final Isar _isar;
  final EncryptionService _encryption;
  final DiaryAudioService _audioService;
  final AppLogger _logger;

  SupabaseDiaryRepository(
    this._supabase,
    this._isar,
    this._encryption,
    this._audioService,
    this._logger,
  );

  String get _userId => _supabase.auth.currentUser?.id ?? '';
  Future<T> _guard<T>(String op, Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (e, s) {
      _logger.e('Error $op', e, s);
      rethrow;
    }
  }

  @override
  Future<List<DiaryEntry>> getLocalEntries({
    String? folderPath,
    List<String>? tags,
    String? searchQuery,
  }) => _guard('getting local entries', () async {
    if (_userId.isEmpty) return <DiaryEntry>[];
    var query = _isar.diaryEntryLocals
        .filter()
        .userIdEqualTo(_userId)
        .deletedAtIsNull();
    if (folderPath != null && folderPath.isNotEmpty) {
      query = query.folderPathEqualTo(folderPath);
    }
    final locals = await query.findAll();
    final filtered = (tags != null && tags.isNotEmpty)
        ? locals.where((l) => (l.tags ?? []).any((t) => tags!.contains(t))).toList()
        : locals;
    return filtered.map(_toDomain).toList();
  });

  @override
  Future<DiaryEntry?> getEntry(String id) => _guard('getting entry', () async {
    final local = await _isar.diaryEntryLocals
        .filter().localIdEqualTo(id).findFirst();
    return local != null ? _toDomain(local) : null;
  });

  @override
  Future<DiaryEntry> createEntry(DiaryEntry entry) => _guard('creating entry', () async {
    final localId = entry.localId ?? '${DateTime.now().millisecondsSinceEpoch}_$_userId';
    final encrypted = _encryption.encryptData(entry.content);

    final local = DiaryEntryLocal()
      ..localId = localId
      ..userId = _userId
      ..titleEncrypted = _encryption.encryptData(entry.title)
      ..contentEncrypted = encrypted
      ..folderPath = entry.folderPath
      ..tags = entry.tags
      ..syncStatus = entry.syncStatus
      ..backupEnabled = entry.backupEnabled
      ..version = entry.version
      ..createdAt = entry.createdAt ?? DateTime.now()
      ..updatedAt = DateTime.now();

    try {
      final meta = jsonDecode(encrypted) as Map<String, dynamic>;
      local.encryptionIv = meta['iv'] as String? ?? '';
      local.encryptionTag = meta['tag'] as String? ?? '';
    } catch (_) {
      local.encryptionIv = '';
      local.encryptionTag = '';
    }
    local.encryptionVersion = entry.encryptionVersion;

    await _isar.writeTxn(() => _isar.diaryEntryLocals.put(local));

    return entry.copyWith(
      id: localId,
      localId: localId,
      createdAt: local.createdAt,
      updatedAt: local.updatedAt,
    );
  });

  @override
  Future<DiaryEntry> updateEntry(DiaryEntry entry) => _guard('updating entry', () async {
    final existing = await _isar.diaryEntryLocals
        .filter().localIdEqualTo(entry.localId!).findFirst();
    if (existing == null) throw Exception('Entry not found');

    await _isar.writeTxn(() async {
      existing
        ..titleEncrypted = _encryption.encryptData(entry.title)
        ..contentEncrypted = _encryption.encryptData(entry.content)
        ..folderPath = entry.folderPath
        ..tags = entry.tags
        ..backupEnabled = entry.backupEnabled
        ..version = entry.version
        ..syncStatus = entry.syncStatus
        ..updatedAt = DateTime.now();
      await _isar.diaryEntryLocals.put(existing);
    });

    return entry.copyWith(updatedAt: existing.updatedAt);
  });

  @override
  Future<void> deleteEntry(String id) => _guard('deleting entry', () async {
    final e = await _isar.diaryEntryLocals
        .filter().localIdEqualTo(id).findFirst();
    if (e != null) {
      await _isar.writeTxn(() async {
        e.deletedAt = DateTime.now();
        e.syncStatus = 'pending';
        await _isar.diaryEntryLocals.put(e);
      });
    }
  });

  @override
  Future<List<String>> getFolders() => _guard('getting folders', () async {
    if (_userId.isEmpty) return <String>[];
    final locals = await _isar.diaryEntryLocals
        .filter().userIdEqualTo(_userId).deletedAtIsNull().findAll();
    return locals.map((l) => l.folderPath ?? 'General').toSet().toList()..sort();
  });

  @override
  Future<List<String>> getAllTags() => _guard('getting tags', () async {
    if (_userId.isEmpty) return <String>[];
    final locals = await _isar.diaryEntryLocals
        .filter().userIdEqualTo(_userId).deletedAtIsNull().findAll();
    final tags = <String>{};
    for (final l in locals) {
      if (l.tags != null) tags.addAll(l.tags!);
    }
    return tags.toList()..sort();
  });

  @override
  Future<void> enableCloudBackup(String id) => _guard('enabling backup', () async {
    await _isar.writeTxn(() async {
      final e = await _isar.diaryEntryLocals
          .filter().localIdEqualTo(id).findFirst();
      if (e != null) {
        e.backupEnabled = true;
        e.syncStatus = 'pending';
        await _isar.diaryEntryLocals.put(e);
      }
    });
  });

  @override
  Future<void> disableCloudBackup(String id) => _guard('disabling backup', () async {
    await _isar.writeTxn(() async {
      final e = await _isar.diaryEntryLocals
          .filter().localIdEqualTo(id).findFirst();
      if (e != null) {
        e.backupEnabled = false;
        await _isar.diaryEntryLocals.put(e);
      }
    });
  });

  @override
  Future<void> syncToCloud() => _guard('syncing to cloud', () async {
    if (_userId.isEmpty) return;
    final pending = await _isar.diaryEntryLocals
        .filter()
        .userIdEqualTo(_userId)
        .backupEnabledEqualTo(true)
        .syncStatusEqualTo('pending')
        .deletedAtIsNull()
        .findAll();

    for (final local in pending) {
      try {
        final json = <String, dynamic>{
          'title_encrypted': local.titleEncrypted,
          'content_encrypted': local.contentEncrypted,
          'encryption_version': local.encryptionVersion,
          'encryption_iv': local.encryptionIv,
          'encryption_tag': local.encryptionTag,
          'folder_path': local.folderPath,
          'tags': local.tags,
          'backup_enabled': true,
          'local_id': local.localId,
          'version': local.version,
        };

        if (local.cloudId != null) {
          await _supabase.from('diary_entries').update(json).eq('id', local.cloudId!);
        } else {
          final map = await _supabase.from('diary_entries').insert(json).select('id').single();
          if (map != null) {
            await _isar.writeTxn(() async {
              local.cloudId = map['id'] as String?;
              await _isar.diaryEntryLocals.put(local);
            });
          }
        }

        await _isar.writeTxn(() async {
          local.syncStatus = 'synced';
          await _isar.diaryEntryLocals.put(local);
        });
      } catch (e) {
        _logger.w('Failed to sync entry ${local.localId}: $e');
      }
    }
  });

  @override
  Future<String> exportDiary({required String password}) => _guard('exporting diary', () async {
    if (!_encryption.isUnlocked) throw Exception('Encriptación bloqueada');
    final all = await _isar.diaryEntryLocals
        .filter().userIdEqualTo(_userId).deletedAtIsNull().findAll();
    final entries = all.map((l) => {
      'title': _decryptSafe(l.titleEncrypted),
      'content': _decryptSafe(l.contentEncrypted),
      'folder': l.folderPath,
      'tags': l.tags,
      'created_at': l.createdAt?.toIso8601String(),
      'updated_at': l.updatedAt?.toIso8601String(),
    }).toList();
    final json = jsonEncode({'version': 1, 'exported_at': DateTime.now().toIso8601String(), 'entries': entries, 'user_id': _userId});
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/diary_export_${DateTime.now().millisecondsSinceEpoch}.json');
    await file.writeAsString(json);
    _logger.i('Diary exported to ${file.path} (${entries.length} entries)');
    return file.path;
  });

  @override
  Future<int> importDiary({required String filePath, required String password}) => _guard('importing diary', () async {
    if (!_encryption.isUnlocked) throw Exception('Encriptación bloqueada');
    final file = File(filePath);
    if (!await file.exists()) throw Exception('Archivo no encontrado');
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final entries = (json['entries'] as List<dynamic>).cast<Map<String, dynamic>>();
    int count = 0;
    for (final e in entries) {
      final localId = 'import_${DateTime.now().millisecondsSinceEpoch}_$count';
      final encrypted = _encryption.encryptData(e['content'] as String? ?? '');
      final meta = jsonDecode(encrypted) as Map<String, dynamic>;
      final local = DiaryEntryLocal()
        ..localId = localId
        ..userId = _userId
        ..titleEncrypted = _encryption.encryptData(e['title'] as String? ?? '')
        ..contentEncrypted = encrypted
        ..encryptionIv = meta['iv'] as String? ?? ''
        ..encryptionTag = meta['tag'] as String? ?? ''
        ..encryptionVersion = 'v1_aes256_gcm'
        ..folderPath = e['folder'] as String? ?? 'General'
        ..tags = (e['tags'] as List<dynamic>?)?.cast<String>() ?? []
        ..syncStatus = 'local'
        ..createdAt = DateTime.tryParse(e['created_at'] as String? ?? '') ?? DateTime.now()
        ..updatedAt = DateTime.now();
      await _isar.writeTxn(() => _isar.diaryEntryLocals.put(local));
      count++;
    }
    _logger.i('Imported $count diary entries');
    return count;
  });

  String _decryptSafe(String data) {
    try { return _encryption.decryptData(data); } catch (_) { return data; }
  }

  @override
  Future<List<DiaryAudio>> getAudioForEntry(String id) => _audioService.getAudioForEntry(id);

  @override
  Future<DiaryAudio> saveAudio(DiaryAudio audio) => _audioService.saveAudio(audio, _userId);

  @override
  Future<DiaryAudio> updateAudioTranscript({
    required String audioId,
    required String transcriptText,
    required String status,
    String? provider,
    String? error,
  }) => _audioService.updateTranscript(
    audioId: audioId,
    transcriptText: transcriptText,
    status: status,
    provider: provider,
    error: error,
  );

  @override
  Future<void> deleteAudio(String id) => _audioService.deleteAudio(id);

  @override
  Future<List<DiaryTemplate>> getTemplates({String? groupingId}) =>
      _guard('getting templates', () async {
    try {
      final filter = groupingId != null && groupingId.isNotEmpty
          ? 'is_public.eq.true,grouping_id.eq.$groupingId'
          : 'is_public.eq.true';
      final list = await _supabase.from('diary_templates').select().or(filter);
      if (list is List) {
        return list.map((j) => DiaryTemplate.fromJson(j as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    return _builtInTemplates;
  });

  static final List<DiaryTemplate> _builtInTemplates = [
    DiaryTemplate(
      id: 'builtin_visit',
      name: 'Visita al Hogar',
      description: 'Registro de una visita domiciliaria',
      contentTemplate: '''## Visita al Hogar

**Fecha:** 
**Familia/Persona:** 
**Dirección:** 

### Resumen de la Visita
- 
- 

### Temas Compartidos
- 

### Próximos Pasos
- [ ] 
- [ ] 

### Observaciones
''',
      tags: ['visita', 'hogar'],
      isPublic: true,
    ),
    DiaryTemplate(
      id: 'builtin_devotional',
      name: 'Reunión Devocional',
      description: 'Registro de una reunión devocional',
      contentTemplate: '''## Reunión Devocional

**Fecha:** 
**Anfitrión:** 
**Tema de la Oración:** 

### Participantes
- 

### Lecturas Compartidas
- 

### Reflexiones
- 

### Próxima Reunión
**Fecha:** 
**Lugar:** 
''',
      tags: ['devocional', 'reunión'],
      isPublic: true,
    ),
    DiaryTemplate(
      id: 'builtin_reflection',
      name: 'Reflexión Personal',
      description: 'Reflexión personal de servicio',
      contentTemplate: '''## Reflexión

**Fecha:** 

### ¿Qué aprendí hoy?
- 

### ¿Cómo serví hoy?
- 

### ¿Qué me gustaría mejorar?
- 

### Cita o Pensamiento del Día
> 

### Agradecimientos
- 
''',
      tags: ['reflexión', 'personal'],
      isPublic: true,
    ),
    DiaryTemplate(
      id: 'builtin_campaign',
      name: 'Campaña de Expansión',
      description: 'Registro de una campaña de enseñanza',
      contentTemplate: '''## Campaña de Expansión

**Fecha:** 
**Sector/Ciclo:** 

### Equipo de Maestros
- 

### Familias Visitadas
1. 
2. 
3. 

### Resultados
- Hogares nuevos:
- Personas contactadas:
- Nuevos amigos:

### Observaciones
''',
      tags: ['campaña', 'enseñanza'],
      isPublic: true,
    ),
  ];

  /// Change diary encryption password. Re-encrypts all entries.
  Future<void> changeDiaryPassword(String newPassword) {
    return _guard('changing diary password', () async {
      final entries = await _isar.diaryEntryLocals
          .filter().userIdEqualTo(_userId).deletedAtIsNull().findAll();

      // Decrypt everything with old key
      final decrypted = <({int id, String title, String content})>[];
      for (final e in entries) {
        decrypted.add((
          id: e.id,
          title: _encryption.decryptData(e.titleEncrypted),
          content: _encryption.decryptData(e.contentEncrypted),
        ));
      }

      // Switch to new key, decrypting with old key for re-encryption
      await _encryption.changePassword(newPassword, (oldKey) async {
        await _isar.writeTxn(() async {
          for (final d in decrypted) {
            final e = await _isar.diaryEntryLocals.get(d.id);
            if (e != null) {
              e.titleEncrypted = _encryption.encryptData(d.title);
              e.contentEncrypted = _encryption.encryptData(d.content);
              e.encryptionVersion = 'v1_aes256_gcm';
              await _isar.diaryEntryLocals.put(e);
            }
          }
        });
      });
    });
  }

  DiaryEntry _toDomain(DiaryEntryLocal local) {
    String title = local.titleEncrypted;
    String content = local.contentEncrypted;
    try { title = _encryption.decryptData(local.titleEncrypted); } catch (_) {}
    try { content = _encryption.decryptData(local.contentEncrypted); } catch (_) {}
    return DiaryEntry(
      id: local.cloudId ?? local.localId,
      userId: local.userId,
      title: title,
      content: content,
      folderPath: local.folderPath ?? 'General',
      tags: local.tags ?? [],
      encryptionVersion: local.encryptionVersion,
      encryptionIv: local.encryptionIv,
      encryptionTag: local.encryptionTag,
      isEncrypted: true,
      syncStatus: local.syncStatus,
      localId: local.localId,
      version: local.version,
      backupEnabled: local.backupEnabled,
      createdAt: local.createdAt,
      updatedAt: local.updatedAt,
      deletedAt: local.deletedAt,
    );
  }
}