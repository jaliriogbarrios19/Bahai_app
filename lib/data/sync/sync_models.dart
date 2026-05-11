/// Sync event emitted by SyncEngine for UI listeners.
class SyncEvent {
  final String type;
  final String? message;
  final DateTime timestamp;

  const SyncEvent({
    required this.type,
    this.message,
    required this.timestamp,
  });
}

/// Snapshot of sync engine status.
class SyncStatusSnapshot {
  final bool isSyncing;
  const SyncStatusSnapshot({this.isSyncing = false});
}
