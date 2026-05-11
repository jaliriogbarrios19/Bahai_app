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
    DateTime? startDate,
    DateTime? endDate,
    @Default(true) bool isActive,
  }) = _Cycle;

  factory Cycle.fromJson(Map<String, dynamic> json) => _$CycleFromJson(json);
}

@freezed
class Grouping with _$Grouping {
  const factory Grouping({
    required String id,
    required String name,
    String? description,
    required String createdByAdminId,
    @Default([]) List<Sector> sectors,
    @Default([]) List<Cycle> cycles,
    @Default({}) Map<String, dynamic> settings,
    String? invitationCode,
    @Default(true) bool isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _Grouping;

  factory Grouping.fromJson(Map<String, dynamic> json) =>
      _$GroupingFromJson(json);
}

@freezed
class GroupingMember with _$GroupingMember {
  const factory GroupingMember({
    required String id,
    required String groupingId,
    required String userId,
    String? displayName,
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
    String? invitedBy,
    DateTime? joinedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _GroupingMember;

  factory GroupingMember.fromJson(Map<String, dynamic> json) =>
      _$GroupingMemberFromJson(json);
}

@freezed
class GroupingPermissions with _$GroupingPermissions {
  const factory GroupingPermissions({
    @Default(false) bool canEditActivities,
    @Default(true) bool canViewReports,
    @Default(false) bool canManageMembers,
    @Default(false) bool canEditSectors,
    @Default(false) bool canExportData,
    @Default(true) bool canUseAi,
  }) = _GroupingPermissions;

  factory GroupingPermissions.fromJson(Map<String, dynamic> json) =>
      _$GroupingPermissionsFromJson(json);
}
