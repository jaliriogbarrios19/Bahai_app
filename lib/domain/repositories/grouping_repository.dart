import '../entities/grouping.dart';

abstract class GroupingRepository {
  /// Get all groupings the current user is a member of.
  Future<List<Grouping>> getUserGroupings();

  /// Get a single grouping by ID.
  Future<Grouping> getGrouping(String groupingId);

  /// Create a new grouping. The creator automatically becomes admin.
  Future<Grouping> createGrouping({
    required String name,
    String? description,
  });

  /// Update grouping settings (admin only).
  Future<Grouping> updateGrouping({
    required String groupingId,
    String? name,
    String? description,
    List<Sector>? sectors,
    List<Cycle>? cycles,
    Map<String, dynamic>? settings,
  });

  /// Join a grouping using an invitation code.
  Future<GroupingMember> joinGrouping(String invitationCode);

  /// Get all members of a grouping.
  Future<List<GroupingMember>> getGroupingMembers(String groupingId);

  /// Invite a member by email (admin/coordinator only).
  Future<void> inviteMember({
    required String groupingId,
    required String email,
    String role = 'member',
  });

  /// Update a member's role or permissions (admin only).
  Future<GroupingMember> updateMember({
    required String groupingId,
    required String memberId,
    String? role,
    Map<String, dynamic>? permissions,
    String? status,
  });

  /// Remove a member from the grouping.
  Future<void> removeMember({
    required String groupingId,
    required String memberId,
  });

  /// Get the current user's role in a grouping.
  Future<GroupingMember?> getCurrentMemberRole(String groupingId);

  /// Regenerate invitation code (admin only).
  Future<String> regenerateInvitationCode(String groupingId);
}
