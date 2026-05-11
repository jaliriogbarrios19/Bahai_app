import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/injection_container.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/repositories/activity_repository.dart';

final reportProvider = FutureProvider.family<ActivityReport?, ({String groupingId, String? sector, String? cycle})>((ref, params) async {
  final repo = sl<ActivityRepository>();
  return repo.generateReport(
    groupingId: params.groupingId,
    sector: params.sector,
    cycle: params.cycle,
  );
});

final recentActivitiesProvider = FutureProvider.family<List<Activity>, String>((ref, groupingId) async {
  final repo = sl<ActivityRepository>();
  final cloud = await repo.fetchCloudActivities(groupingId);
  cloud.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
  return cloud.take(10).toList();
});
