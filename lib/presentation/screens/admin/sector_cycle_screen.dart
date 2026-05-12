import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../domain/entities/grouping.dart';
import '../../../../domain/repositories/grouping_repository.dart';
import '../../providers/grouping_providers.dart';
import 'sector_cycle_tabs.dart';

class SectorCycleScreen extends ConsumerStatefulWidget {
  const SectorCycleScreen({super.key});

  @override
  ConsumerState<SectorCycleScreen> createState() => _SectorCycleScreenState();
}

class _SectorCycleScreenState extends ConsumerState<SectorCycleScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Grouping? _grouping(WidgetRef ref) {
    final id = ref.watch(selectedGroupingIdProvider);
    if (id == null) return null;
    final groups = ref.watch(groupingListProvider).valueOrNull ?? [];
    return groups
        .cast<Grouping?>()
        .firstWhere((g) => g?.id == id, orElse: () => null);
  }

  Future<void> _saveGrouping(WidgetRef ref, Grouping updated) async {
    final repo = sl<GroupingRepository>();
    await repo.updateGrouping(
      groupingId: updated.id,
      sectors: updated.sectors,
      cycles: updated.cycles,
    );
    ref.invalidate(groupingListProvider);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Sectores y Ciclos'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Sectores'),
            Tab(text: 'Ciclos'),
          ],
        ),
      ),
      body: Consumer(
        builder: (context, ref, _) {
          final grouping = _grouping(ref);
          if (grouping == null) {
            return const Center(child: Text('Selecciona una agrupación'));
          }
          return TabBarView(
            controller: _tabController,
            children: [
              SectorTab(grouping: grouping, onSave: (u) => _saveGrouping(ref, u)),
              CycleTab(grouping: grouping, onSave: (u) => _saveGrouping(ref, u)),
            ],
          );
        },
      ),
    );
  }
}
