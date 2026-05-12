import 'package:freezed_annotation/freezed_annotation.dart';

part 'grouping.freezed.dart';
part 'grouping.g.dart';

@freezed
class Sector with _$Sector {
  const factory Sector({
    required String id,
    required String name,
    String? description,
  }) = _Sector;

  factory Sector.fromJson(Map<String, dynamic> json) => _$SectorFromJson(json);
}

@freezed
class Cycle with _$Cycle {
  const factory Cycle({
    required String id,
    required String name,
    @JsonKey(name: 'start_date') DateTime? startDate,
    @JsonKey(name: 'end_date') DateTime? endDate,
    @JsonKey(name: 'is_active') @Default(true) bool isActive,
  }) = _Cycle;

  factory Cycle.fromJson(Map<String, dynamic> json) => _$CycleFromJson(json);
}

@freezed
class Grouping with _$Grouping {
  const factory Grouping({
    required String id,
    required String name,
    String? description,
    @JsonKey(name: 'created_by_admin_id') required String createdByAdminId,
    @Default([]) List<Sector> sectors,
    @Default([]) List<Cycle> cycles,
    @Default({}) Map<String, dynamic> settings,
    @JsonKey(name: 'invitation_code') String? invitationCode,
    @JsonKey(name: 'is_active') @Default(true) bool isActive,
    @JsonKey(name: 'created_at') DateTime? createdAt,
    @JsonKey(name: 'updated_at') DateTime? updatedAt,
  }) = _Grouping;

  factory Grouping.fromJson(Map<String, dynamic> json) =>
      _$GroupingFromJson(json);
}

@freezed
class GroupingMember with _$GroupingMember {
  const factory GroupingMember({
    required String id,
    @JsonKey(name: 'grouping_id') required String groupingId,
    @JsonKey(name: 'user_id') required String userId,
    @JsonKey(name: 'display_name') String? displayName,
    String? email,
    @Default('member') String role,
    @Default({
      'can_edit_activities': false,
      'can_view_reports': true,
      'can_manage_members': false,
      'can_edit_sectors': false,
      'can_export_data': false,
      'can_use_ai': true,
    })
    Map<String, dynamic> permissions,
    @Default('pending') String status,
    @JsonKey(name: 'invited_by') String? invitedBy,
    @JsonKey(name: 'joined_at') DateTime? joinedAt,
    @JsonKey(name: 'created_at') DateTime? createdAt,
    @JsonKey(name: 'updated_at') DateTime? updatedAt,
  }) = _GroupingMember;

  factory GroupingMember.fromJson(Map<String, dynamic> json) =>
      _$GroupingMemberFromJson(json);
}

@freezed
class GroupingPermissions with _$GroupingPermissions {
  const factory GroupingPermissions({
    @JsonKey(name: 'can_edit_activities') @Default(false) bool canEditActivities,
    @JsonKey(name: 'can_view_reports') @Default(true) bool canViewReports,
    @JsonKey(name: 'can_manage_members') @Default(false) bool canManageMembers,
    @JsonKey(name: 'can_edit_sectors') @Default(false) bool canEditSectors,
    @JsonKey(name: 'can_export_data') @Default(false) bool canExportData,
    @JsonKey(name: 'can_use_ai') @Default(true) bool canUseAi,
  }) = _GroupingPermissions;

  factory GroupingPermissions.fromJson(Map<String, dynamic> json) =>
      _$GroupingPermissionsFromJson(json);
}
