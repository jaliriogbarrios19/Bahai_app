import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/injection_container.dart';
import '../../../domain/entities/grouping.dart';
import '../../../domain/repositories/grouping_repository.dart';

final groupingListProvider = FutureProvider<List<Grouping>>((ref) async {
  final repo = sl<GroupingRepository>();
  return repo.getUserGroupings();
});

final selectedGroupingIdProvider = StateProvider<String?>((ref) => null);

final selectedGroupingProvider = Provider<AsyncValue<Grouping?>>((ref) {
  final id = ref.watch(selectedGroupingIdProvider);
  final list = ref.watch(groupingListProvider);
  if (id == null) return const AsyncValue.data(null);
  return list.whenData((groupings) =>
      groupings.cast<Grouping?>().firstWhere((g) => g?.id == id, orElse: () => null));
});

final currentMemberProvider = FutureProvider.family<GroupingMember?, String>((ref, groupingId) async {
  if (groupingId.isEmpty) return null;
  final repo = sl<GroupingRepository>();
  return repo.getCurrentMemberRole(groupingId);
});

final isAdminProvider = Provider<bool>((ref) {
  final id = ref.watch(selectedGroupingIdProvider);
  if (id == null) return false;
  final member = ref.watch(currentMemberProvider(id));
  return member.valueOrNull?.role == 'admin';
});

final groupMembersProvider = FutureProvider.family<List<GroupingMember>, String>((ref, groupingId) async {
  final repo = sl<GroupingRepository>();
  return repo.getGroupingMembers(groupingId);
});
