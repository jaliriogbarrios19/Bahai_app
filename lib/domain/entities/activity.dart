import 'package:freezed_annotation/freezed_annotation.dart';

part 'activity.freezed.dart';
part 'activity.g.dart';

@freezed
class Activity with _$Activity {
  const factory Activity({
    String? id,
    @JsonKey(name: 'grouping_id') required String groupingId,
    @JsonKey(name: 'user_id') required String userId,
    @Default('visit') String type,
    required DateTime date,
    String? cycle,
    String? sector,
    @JsonKey(name: 'visited_name') String? visitedName,
    @Default('unknown') String condition,
    @JsonKey(name: 'is_new_home') @Default(false) bool isNewHome,
    @JsonKey(name: 'prayer_held') @Default(false) bool prayerHeld,
    @JsonKey(name: 'is_expansion_campaign') @Default(false) bool isExpansionCampaign,
    @Default([]) List<String> teachers,
    String? purpose,
    @JsonKey(name: 'num_persons') int? numPersons,
    String? notes,
    @JsonKey(name: 'template_id') String? templateId,
    @JsonKey(name: 'custom_data') @Default({}) Map<String, dynamic> customData,
    @JsonKey(name: 'created_by') required String createdBy,
    @JsonKey(name: 'updated_by') String? updatedBy,
    @JsonKey(name: 'sync_status') @Default('local') String syncStatus,
    @JsonKey(name: 'local_id') String? localId,
    @JsonKey(name: 'sync_hash') String? syncHash,
    @Default(1) int version,
    @JsonKey(name: 'created_at') DateTime? createdAt,
    @JsonKey(name: 'updated_at') DateTime? updatedAt,
    @JsonKey(name: 'deleted_at') DateTime? deletedAt,
  }) = _Activity;

  factory Activity.fromJson(Map<String, dynamic> json) =>
      _$ActivityFromJson(json);
}

/// Represents an audit log entry for activity changes.
@freezed
class ActivityAuditEntry with _$ActivityAuditEntry {
  const factory ActivityAuditEntry({
    required String id,
    @JsonKey(name: 'activity_id') required String activityId,
    @JsonKey(name: 'user_id') required String userId,
    required String action,
    @Default({}) Map<String, dynamic> changes,
    @JsonKey(name: 'created_at') DateTime? createdAt,
  }) = _ActivityAuditEntry;

  factory ActivityAuditEntry.fromJson(Map<String, dynamic> json) =>
      _$ActivityAuditEntryFromJson(json);
}

/// Summary/aggregate data for reports.
@freezed
class ActivityReport with _$ActivityReport {
  const factory ActivityReport({
    @JsonKey(name: 'grouping_id') required String groupingId,
    String? cycle,
    String? sector,
    @JsonKey(name: 'total_activities') required int totalActivities,
    @JsonKey(name: 'total_homes') required int totalHomes,
    @JsonKey(name: 'total_bahais') required int totalBahais,
    @JsonKey(name: 'total_sympathizers') required int totalSympathizers,
    @JsonKey(name: 'total_campaigns') required int totalCampaigns,
    @JsonKey(name: 'total_prayers_held') required int totalPrayersHeld,
    @JsonKey(name: 'unique_teachers') required List<String> uniqueTeachers,
    @JsonKey(name: 'total_persons_visited') required int totalPersonsVisited,
  }) = _ActivityReport;

  factory ActivityReport.fromJson(Map<String, dynamic> json) =>
      _$ActivityReportFromJson(json);
}
