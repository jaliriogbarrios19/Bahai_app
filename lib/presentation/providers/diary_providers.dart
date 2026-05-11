import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/injection_container.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/repositories/diary_repository.dart';

final diaryRepositoryProvider = Provider<DiaryRepository>((ref) {
  return sl<DiaryRepository>();
});

final diaryEntriesProvider = FutureProvider.family<List<DiaryEntry>, String?>((ref, search) async {
  final repo = ref.watch(diaryRepositoryProvider);
  return repo.getLocalEntries(searchQuery: search);
});

final diaryFolderProvider = FutureProvider<List<String>>((ref) async {
  final repo = ref.watch(diaryRepositoryProvider);
  return repo.getFolders();
});

final diaryTagsProvider = FutureProvider<List<String>>((ref) async {
  final repo = ref.watch(diaryRepositoryProvider);
  return repo.getAllTags();
});

final diaryFolderFilterProvider = StateProvider<String?>((ref) => null);

final filteredDiaryEntriesProvider = FutureProvider<List<DiaryEntry>>((ref) async {
  final repo = ref.watch(diaryRepositoryProvider);
  final folder = ref.watch(diaryFolderFilterProvider);
  return repo.getLocalEntries(folderPath: folder);
});

final diaryEntryProvider = FutureProvider.family<DiaryEntry?, String>((ref, id) async {
  final repo = ref.watch(diaryRepositoryProvider);
  return repo.getEntry(id);
});

final diaryTemplatesProvider = FutureProvider<List<DiaryTemplate>>((ref) async {
  final repo = ref.watch(diaryRepositoryProvider);
  return repo.getTemplates();
});
