import 'package:freezed_annotation/freezed_annotation.dart';

part 'activity.freezed.dart';
part 'activity.g.dart';

@freezed
class Activity with _$Activity {
  const factory Activity({
    String? id,
    required String groupingId,
    required String userId,
    @Default('visit') String type,
    required DateTime date,
    String? cycle,
    String? sector,
    String? visitedName,
    @Default('unknown') String condition,
    @Default(false) bool isNewHome,
    @Default(false) bool prayerHeld,
    @Default(false) bool isExpansionCampaign,
    @Default([]) List<String> teachers,
    String? purpose,
    int? numPersons,
    String? notes,
    String? templateId,
    @Default({}) Map<String, dynamic> customData,
    required String createdBy,
    String? updatedBy,
    @Default('local') String syncStatus,
    String? localId,
    String? syncHash,
    @Default(1) int version,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) = _Activity;

  factory Activity.fromJson(Map<String, dynamic> json) =>
      _$ActivityFromJson(json);
}

/// Represents an audit log entry for activity changes.
@freezed
class ActivityAuditEntry with _$ActivityAuditEntry {
  const factory ActivityAuditEntry({
    required String id,
    required String activityId,
    required String userId,
    required String action,
    @Default({}) Map<String, dynamic> changes,
    DateTime? createdAt,
  }) = _ActivityAuditEntry;

  factory ActivityAuditEntry.fromJson(Map<String, dynamic> json) =>
      _$ActivityAuditEntryFromJson(json);
}

/// Summary/aggregate data for reports.
@freezed
class ActivityReport with _$ActivityReport {
  const factory ActivityReport({
    required String groupingId,
    String? cycle,
    String? sector,
    required int totalActivities,
    required int totalHomes,
    required int totalBahais,
    required int totalSympathizers,
    required int totalCampaigns,
    required int totalPrayersHeld,
    required List<String> uniqueTeachers,
    required int totalPersonsVisited,
  }) = _ActivityReport;

  factory ActivityReport.fromJson(Map<String, dynamic> json) =>
      _$ActivityReportFromJson(json);
}
