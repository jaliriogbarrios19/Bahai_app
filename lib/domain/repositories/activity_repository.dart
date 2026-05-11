import '../entities/activity.dart';

abstract class ActivityRepository {
  // ── Local operations ──

  /// Get all local activities for a grouping.
  Future<List<Activity>> getLocalActivities(String groupingId);

  /// Get a single activity by ID (checks local first, then cloud).
  Future<Activity?> getActivity(String activityId);

  /// Save an activity locally (offline).
  Future<Activity> saveActivityLocal(Activity activity);

  /// Update an activity locally.
  Future<Activity> updateActivityLocal(Activity activity);

  /// Soft-delete an activity locally.
  Future<void> deleteActivityLocal(String activityId);

  // ── Cloud operations ──

  /// Fetch activities from Supabase for a grouping.
  Future<List<Activity>> fetchCloudActivities(String groupingId);

  /// Save activity to Supabase.
  Future<Activity> saveActivityCloud(Activity activity);

  /// Update activity on Supabase.
  Future<Activity> updateActivityCloud(Activity activity);

  /// Soft-delete activity on Supabase.
  Future<void> deleteActivityCloud(String activityId);

  // ── Reports ──

  /// Generate activity report for a grouping, filtered by cycle/sector.
  Future<ActivityReport> generateReport({
    required String groupingId,
    String? cycle,
    String? sector,
    DateTime? startDate,
    DateTime? endDate,
  });
}
