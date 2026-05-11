import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/activity_template.dart';

class ActivityTemplateRepository {
  final SupabaseClient _supabase;
  final AppLogger _logger;

  ActivityTemplateRepository(this._supabase, this._logger);

  String get _uid => _supabase.auth.currentUser?.id ?? '';

  Future<List<ActivityTemplate>> getByGrouping(String groupingId) async {
    final list = await _supabase.from('activity_templates').select()
        .eq('grouping_id', groupingId).eq('is_active', true)
        .order('created_at');
    return list.map((j) => ActivityTemplate.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<ActivityTemplate> create(ActivityTemplate t) async {
    final map = await _supabase.from('activity_templates').insert({
      'grouping_id': t.groupingId,
      'name': t.name, 'description': t.description,
      'color': t.color, 'icon': t.icon,
      'fields': t.fields.map((f) => f.toJson()).toList(),
      'is_active': true, 'created_by': _uid,
      'created_at': DateTime.now().toIso8601String(),
    }).select().single();
    return ActivityTemplate.fromJson(map!);
  }

  Future<ActivityTemplate> update(ActivityTemplate t) async {
    final map = await _supabase.from('activity_templates').update({
      'name': t.name, 'description': t.description,
      'color': t.color, 'icon': t.icon,
      'fields': t.fields.map((f) => f.toJson()).toList(),
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', t.id!).select().single();
    return ActivityTemplate.fromJson(map!);
  }

  Future<void> delete(String id) async {
    await _supabase.from('activity_templates').update({
      'is_active': false, 'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }
}
