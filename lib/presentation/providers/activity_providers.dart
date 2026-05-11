import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/injection_container.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/repositories/activity_repository.dart';

final allActivitiesProvider = FutureProvider.family<List<Activity>, String>((ref, groupingId) async {
  final repo = sl<ActivityRepository>();
  final cloud = await repo.fetchCloudActivities(groupingId);
  final local = await repo.getLocalActivities(groupingId);
  final merged = <String, Activity>{};
  for (final a in local) {
    final key = a.id ?? a.localId ?? '';
    merged[key] = a;
  }
  for (final a in cloud) {
    final key = a.id ?? a.localId ?? '';
    if (!merged.containsKey(key) || (a.updatedAt ?? DateTime(2000)).isAfter(merged[key]!.updatedAt ?? DateTime(2000))) {
      merged[key] = a;
    }
  }
  final list = merged.values.toList();
  list.sort((a, b) => (b.updatedAt ?? DateTime(2000)).compareTo(a.updatedAt ?? DateTime(2000)));
  return list;
});

final activityFilterProvider = StateProvider<Map<String, String?>>((ref) => {
  'sector': null,
  'cycle': null,
  'type': null,
  'search': null,
});

final filteredActivitiesProvider = Provider.family<List<Activity>, String>((ref, groupingId) {
  final activities = ref.watch(allActivitiesProvider(groupingId)).valueOrNull ?? [];
  final filters = ref.watch(activityFilterProvider);
  return activities.where((a) {
    if (filters['sector'] != null && a.sector != filters['sector']) return false;
    if (filters['cycle'] != null && a.cycle != filters['cycle']) return false;
    if (filters['type'] != null && a.type != filters['type']) return false;
    if (filters['search'] != null && filters['search']!.isNotEmpty) {
      final q = filters['search']!.toLowerCase();
      if (!(a.visitedName?.toLowerCase().contains(q) ?? false) &&
          !(a.notes?.toLowerCase().contains(q) ?? false) &&
          !(a.purpose?.toLowerCase().contains(q) ?? false)) {
        return false;
      }
    }
    return true;
  }).toList();
});

final activityStatsProvider = Provider.family<Map<String, int>, String>((ref, groupingId) {
  final activities = ref.watch(allActivitiesProvider(groupingId)).valueOrNull ?? [];
  int totalHomes = 0, totalBahais = 0, totalSympathizers = 0, totalCampaigns = 0;
  for (final a in activities) {
    if (a.isNewHome) totalHomes++;
    if (a.condition == 'bahai') totalBahais++;
    if (a.condition == 'sympathizer') totalSympathizers++;
    if (a.isExpansionCampaign) totalCampaigns++;
  }
  return {
    'total': activities.length,
    'homes': totalHomes,
    'bahais': totalBahais,
    'sympathizers': totalSympathizers,
    'campaigns': totalCampaigns,
  };
});

final groupedActivitiesProvider = Provider.family<Map<String, List<Activity>>, String>((ref, groupingId) {
  final activities = ref.watch(filteredActivitiesProvider(groupingId));
  final grouped = <String, List<Activity>>{};
  for (final a in activities) {
    final key = a.sector ?? 'Sin sector';
    grouped.putIfAbsent(key, () => []).add(a);
  }
  final sortedKeys = grouped.keys.toList()..sort();
  return {for (final k in sortedKeys) k: grouped[k]!};
});
