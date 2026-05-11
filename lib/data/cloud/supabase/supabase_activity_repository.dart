import 'dart:convert';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/repositories/activity_repository.dart';
import '../../local/isar_models/isar_models.dart';

class SupabaseActivityRepository implements ActivityRepository {
  final SupabaseClient _supabase;
  final AppLogger _logger;
  final Isar _isar;

  SupabaseActivityRepository(this._supabase, this._logger, this._isar);

  Activity _fromLocal(ActivityLocal local) {
    return Activity(
      id: local.cloudId, groupingId: local.groupingId, userId: local.userId,
      type: local.type, date: local.date, cycle: local.cycle, sector: local.sector,
      visitedName: local.visitedName, condition: local.condition,
      isNewHome: local.isNewHome, prayerHeld: local.prayerHeld,
      isExpansionCampaign: local.isExpansionCampaign, teachers: local.teachers ?? [],
      purpose: local.purpose, numPersons: local.numPersons, notes: local.notes,
      templateId: local.templateId,
      customData: local.customDataJson != null
          ? (jsonDecode(local.customDataJson!) as Map<String, dynamic>)
          : const {},
      createdBy: local.createdBy, updatedBy: local.updatedBy,
      syncStatus: local.syncStatus, localId: local.localId,
      syncHash: local.syncHash, version: local.version,
      createdAt: local.createdAt, updatedAt: local.updatedAt, deletedAt: local.deletedAt,
    );
  }

  ActivityLocal _toLocal(Activity activity) {
    return ActivityLocal()
      ..localId = activity.localId ?? const Uuid().v4()
      ..cloudId = activity.id
      ..groupingId = activity.groupingId
      ..userId = activity.userId
      ..type = activity.type
      ..date = activity.date
      ..cycle = activity.cycle
      ..sector = activity.sector
      ..visitedName = activity.visitedName
      ..condition = activity.condition
      ..isNewHome = activity.isNewHome
      ..prayerHeld = activity.prayerHeld
      ..isExpansionCampaign = activity.isExpansionCampaign
      ..teachers = activity.teachers?.toList() ?? []
      ..purpose = activity.purpose
      ..numPersons = activity.numPersons
      ..notes = activity.notes
      ..templateId = activity.templateId
      ..customDataJson = activity.customData != null ? jsonEncode(activity.customData) : null
      ..createdBy = activity.createdBy
      ..notes = activity.notes
      ..templateId = activity.templateId
      ..customDataJson = activity.customData != null ? jsonEncode(activity.customData) : null
      ..notes = activity.notes
      ..createdBy = activity.createdBy
      ..updatedBy = activity.updatedBy
      ..syncStatus = activity.syncStatus
      ..syncHash = activity.syncHash
      ..version = activity.version
      ..createdAt = activity.createdAt
      ..updatedAt = activity.updatedAt
      ..deletedAt = activity.deletedAt;
  }

  @override
  Future<List<Activity>> getLocalActivities(String groupingId) async {
    final locals = await _isar.activityLocals
        .filter().groupingIdEqualTo(groupingId).deletedAtIsNull().findAll();
    return locals.map(_fromLocal).toList();
  }

  @override
  Future<Activity?> getActivity(String activityId) async {
    final local = await _isar.activityLocals
        .filter().anyOf([activityId], (q, id) => q.cloudIdEqualTo(id).or().localIdEqualTo(id)).findFirst();
    if (local != null) return _fromLocal(local);
    try {
      final map = await _supabase.from('activities').select().eq('id', activityId).single();
      return map != null ? Activity.fromJson(map) : null;
    } catch (e, s) { _logger.e('Error getting activity', e, s); rethrow; }
  }

  @override
  Future<Activity> saveActivityLocal(Activity activity) async {
    final local = _toLocal(activity);
    await _isar.writeTxn(() => _isar.activityLocals.put(local));
    return _fromLocal(local);
  }

  @override
  Future<Activity> updateActivityLocal(Activity activity) async {
    final existing = activity.localId != null
        ? await _isar.activityLocals.filter().localIdEqualTo(activity.localId!).findFirst() : null;
    final local = _toLocal(activity);
    if (existing != null) local.id = existing.id;
    await _isar.writeTxn(() => _isar.activityLocals.put(local));
    return _fromLocal(local);
  }

  @override
  Future<void> deleteActivityLocal(String activityId) async {
    final local = await _isar.activityLocals
        .filter().anyOf([activityId], (q, id) => q.cloudIdEqualTo(id).or().localIdEqualTo(id)).findFirst();
    if (local != null) {
      await _isar.writeTxn(() async { local.deletedAt = DateTime.now(); await _isar.activityLocals.put(local); });
    }
  }

  @override
  Future<List<Activity>> fetchCloudActivities(String groupingId) async {
    try {
      final list = await _supabase.from('activities').select()
          .eq('grouping_id', groupingId).isFilter('deleted_at', null).order('date', ascending: false);
      return list.map((json) => Activity.fromJson(json as Map<String, dynamic>)).toList();
    } catch (e, s) { _logger.e('Error fetching cloud activities', e, s); rethrow; }
  }

  @override
  Future<Activity> saveActivityCloud(Activity activity) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');
      final json = activity.toJson();
      json.remove('id'); json.remove('createdAt'); json.remove('updatedAt'); json.remove('deletedAt');
      final map = await _supabase.from('activities').insert(json).select().single();
      return Activity.fromJson(map!);
    } catch (e, s) { _logger.e('Error saving to cloud', e, s); rethrow; }
  }

  @override
  Future<Activity> updateActivityCloud(Activity activity) async {
    try {
      if (activity.id == null) throw Exception('Activity ID required');
      final json = activity.toJson();
      json.remove('id'); json.remove('createdAt'); json.remove('deletedAt');
      json['updatedAt'] = DateTime.now().toIso8601String();
      final map = await _supabase.from('activities').update(json).eq('id', activity.id!).select().single();
      return Activity.fromJson(map!);
    } catch (e, s) { _logger.e('Error updating in cloud', e, s); rethrow; }
  }

  @override
  Future<void> deleteActivityCloud(String activityId) async {
    await _supabase.from('activities')
        .update({'deleted_at': DateTime.now().toIso8601String()}).eq('id', activityId);
  }

  @override
  Future<ActivityReport> generateReport({
    required String groupingId, String? cycle, String? sector,
    DateTime? startDate, DateTime? endDate,
  }) async {
    try {
      var query = _supabase.from('activities').select()
          .eq('grouping_id', groupingId).isFilter('deleted_at', null);
      if (cycle != null && cycle.isNotEmpty) query.eq('cycle', cycle);
      if (sector != null && sector.isNotEmpty) query.eq('sector', sector);
      if (startDate != null) query.gte('date', startDate.toIso8601String().split('T')[0]);
      if (endDate != null) query.lte('date', endDate.toIso8601String().split('T')[0]);
      final list = await query;
      final activities = list.map((json) => Activity.fromJson(json as Map<String, dynamic>)).toList();
      int totalHomes = 0, totalBahais = 0, totalSympathizers = 0, totalCampaigns = 0, totalPrayersHeld = 0, totalPersonsVisited = 0;
      final uniqueTeachers = <String>{};
      for (final a in activities) {
        if (a.condition == 'bahai') totalBahais++;
        if (a.condition == 'sympathizer') totalSympathizers++;
        if (a.isNewHome) totalHomes++;
        if (a.prayerHeld) totalPrayersHeld++;
        if (a.isExpansionCampaign) totalCampaigns++;
        if (a.numPersons != null) totalPersonsVisited += a.numPersons!;
        if (a.teachers != null) uniqueTeachers.addAll(a.teachers!);
      }
      return ActivityReport(
        groupingId: groupingId, cycle: cycle, sector: sector,
        totalActivities: activities.length, totalHomes: totalHomes,
        totalBahais: totalBahais, totalSympathizers: totalSympathizers,
        totalCampaigns: totalCampaigns, totalPrayersHeld: totalPrayersHeld,
        uniqueTeachers: uniqueTeachers.toList(), totalPersonsVisited: totalPersonsVisited,
      );
    } catch (e, s) { _logger.e('Error generating report', e, s); rethrow; }
  }
}
