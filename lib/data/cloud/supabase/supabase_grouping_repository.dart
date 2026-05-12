import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/grouping.dart';
import '../../../domain/repositories/grouping_repository.dart';

class SupabaseGroupingRepository implements GroupingRepository {
  final SupabaseClient _supabase;
  final AppLogger _logger;

  SupabaseGroupingRepository(this._supabase, this._logger);

  String get _uid => _supabase.auth.currentUser?.id ?? '';

  Future<T> _guard<T>(String op, Future<T> Function() fn) async {
    try { return await fn(); }
    catch (e, s) { _logger.e('Error $op', e, s); rethrow; }
  }

  Future<void> _ensureRole(String groupingId, List<String> allowedRoles) async {
    if (_uid.isEmpty) throw Exception('Not authenticated');
    final resp = await _supabase
        .from('grouping_members')
        .select('role')
        .eq('grouping_id', groupingId)
        .eq('user_id', _uid)
        .single();
    if (resp == null || !allowedRoles.contains(resp['role'] as String?)) {
      throw Exception('Insufficient permissions');
    }
  }

  @override
  Future<List<Grouping>> getUserGroupings() => _guard('getting groupings', () async {
    if (_uid.isEmpty) return <Grouping>[];
    final list = await _supabase.from('grouping_members').select('''
      grouping_id, groupings(id, name, description, created_by_admin_id,
        sectors, cycles, settings, invitation_code, is_active, created_at, updated_at)
    ''').eq('user_id', _uid).eq('status', 'active');
    return (list).where((i) => i['groupings'] != null)
        .map((i) => Grouping.fromJson(i['groupings'] as Map<String, dynamic>)).toList();
  });

  @override
  Future<Grouping> getGrouping(String id) => _guard('getting grouping', () async {
    final map = await _supabase.from('groupings').select().eq('id', id).single();
    return Grouping.fromJson(map!);
  });

  @override
  Future<Grouping> createGrouping({required String name, String? description}) =>
      _guard('creating grouping', () async {
    final map = await _supabase.from('groupings').insert({
      'name': name, 'description': description, 'created_by_admin_id': _uid,
    }).select().single();
    await _supabase.from('grouping_members').insert({
      'grouping_id': map!['id'], 'user_id': _uid,
      'role': 'admin', 'status': 'active',
    });
    return Grouping.fromJson(map);
  });

  @override
  Future<Grouping> updateGrouping({
    required String groupingId, String? name, String? description,
    List<Sector>? sectors, List<Cycle>? cycles, Map<String, dynamic>? settings,
  }) => _guard('updating grouping', () async {
    final updates = <String, dynamic>{};
    if (name != null) updates['name'] = name;
    if (description != null) updates['description'] = description;
    if (sectors != null) updates['sectors'] = sectors;
    if (cycles != null) updates['cycles'] = cycles;
    if (settings != null) updates['settings'] = settings;
    updates['updated_at'] = DateTime.now().toIso8601String();
    final map = await _supabase.from('groupings')
        .update(updates).eq('id', groupingId).select().single();
    return Grouping.fromJson(map!);
  });

  @override
  Future<GroupingMember> joinGrouping(String code) => _guard('joining grouping', () async {
    final gMap = await _supabase.from('groupings')
        .select('id').eq('invitation_code', code).single();
    if (gMap == null) throw Exception('Invalid invitation code');
    final mMap = await _supabase.from('grouping_members').insert({
      'grouping_id': gMap['id'], 'user_id': _uid,
      'role': 'member', 'status': 'pending',
    }).select().single();
    return GroupingMember.fromJson(mMap!);
  });

  @override
  Future<List<GroupingMember>> getGroupingMembers(String id) =>
      _guard('getting members', () async {
    final list = await _supabase.from('grouping_members').select('''
      id, user_id, display_name, email, role, permissions, status,
      invited_by, joined_at, created_at, updated_at
    ''').eq('grouping_id', id);
    return list.map((j) => GroupingMember.fromJson(j as Map<String, dynamic>)).toList();
  });

  @override
  Future<void> inviteMember({
    required String groupingId, required String email, String role = 'member',
  }) => _guard('inviting member', () async {
    await _ensureRole(groupingId, ['admin', 'coordinator']);
    final eMap = await _supabase.from('profiles')
        .select('id').ilike('email', email).single();
    if (eMap == null) throw Exception('User not found');
    await _supabase.from('grouping_members').insert({
      'grouping_id': groupingId, 'user_id': eMap['id'],
      'role': role, 'status': 'pending', 'invited_by': _uid,
    });
  });

  @override
  Future<GroupingMember> updateMember({
    required String groupingId, required String memberId,
    String? role, Map<String, dynamic>? permissions, String? status,
  }) => _guard('updating member', () async {
    await _ensureRole(groupingId, ['admin']);
    final updates = <String, dynamic>{};
    if (role != null) updates['role'] = role;
    if (permissions != null) updates['permissions'] = permissions;
    if (status != null) updates['status'] = status;
    updates['updated_at'] = DateTime.now().toIso8601String();
    final map = await _supabase.from('grouping_members')
        .update(updates).eq('id', memberId).select().single();
    return GroupingMember.fromJson(map!);
  });

  @override
  Future<void> removeMember({required String groupingId, required String memberId}) =>
      _guard('removing member', () async {
    await _ensureRole(groupingId, ['admin']);
    await _supabase.from('grouping_members').delete().eq('id', memberId);
  });

  @override
  Future<GroupingMember?> getCurrentMemberRole(String id) => _guard('getting role', () async {
    if (_uid.isEmpty) return null;
    final map = await _supabase.from('grouping_members').select()
        .eq('grouping_id', id).eq('user_id', _uid).single();
    return map != null ? GroupingMember.fromJson(map) : null;
  });

  @override
  Future<String> regenerateInvitationCode(String id) => _guard('regenerating code', () async {
    await _ensureRole(id, ['admin']);
    final map = await _supabase
        .rpc('regenerate_invitation_code', params: {'p_grouping_id': id}).single();
    return map!['regenerate_invitation_code'] as String? ?? '';
  });
}
