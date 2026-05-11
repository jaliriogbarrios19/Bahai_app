import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/injection_container.dart';
import '../../data/sync/sync_models.dart';
import '../../data/sync/sync_engine.dart';

class SyncStatus {
  final bool isSyncing;
  final int pendingCount;
  final int failedCount;
  final DateTime? lastSyncTime;
  final String? lastError;

  const SyncStatus({
    this.isSyncing = false,
    this.pendingCount = 0,
    this.failedCount = 0,
    this.lastSyncTime,
    this.lastError,
  });

  bool get hasFailedOperations => failedCount > 0;
  bool get hasPendingOperations => pendingCount > 0;

  String get summary {
    if (isSyncing) return 'Sincronizando...';
    if (hasFailedOperations) return '$failedCount fallos';
    if (hasPendingOperations) return '$pendingCount pendientes';
    if (lastSyncTime != null) return 'Sincronizado';
    return 'Sin sincronizar';
  }
}

class SyncStatusNotifier extends StateNotifier<SyncStatus> {
  StreamSubscription<SyncEvent>? _eventSub;
  late final Timer _timer;
  final SyncEngine _engine;

  SyncStatusNotifier(this._engine) : super(const SyncStatus()) {
    _eventSub = _engine.events.listen(_onEvent);
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _refresh());
  }

  void _onEvent(SyncEvent event) {
    if (event.type == 'started') {
      state = SyncStatus(
        isSyncing: true,
        pendingCount: state.pendingCount,
        failedCount: state.failedCount,
        lastSyncTime: state.lastSyncTime,
      );
    } else if (event.type == 'completed') {
      _refresh();
      state = SyncStatus(
        isSyncing: false,
        pendingCount: state.pendingCount,
        failedCount: state.failedCount,
        lastSyncTime: DateTime.now(),
      );
    } else if (event.type == 'error') {
      state = SyncStatus(
        isSyncing: false,
        pendingCount: state.pendingCount,
        failedCount: state.failedCount + 1,
        lastError: event.message,
        lastSyncTime: state.lastSyncTime,
      );
    }
  }

  Future<void> _refresh() async {
    try {
      final pending = await _engine.getPendingCount();
      final failed = await _engine.getFailedOperations();
      state = SyncStatus(
        isSyncing: state.isSyncing,
        pendingCount: pending,
        failedCount: failed.length,
        lastError: failed.isNotEmpty ? failed.first.lastError : null,
        lastSyncTime: state.lastSyncTime,
      );
    } catch (_) {}
  }

  void retryAll() {
    final failed = _engine.getFailedOperations();
    failed.then((ops) {
      for (final op in ops) {
        _engine.retryOperation(op.id);
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _timer.cancel();
    super.dispose();
  }
}

final syncStatusProvider = StateNotifierProvider<SyncStatusNotifier, SyncStatus>((ref) {
  return SyncStatusNotifier(sl<SyncEngine>());
});
