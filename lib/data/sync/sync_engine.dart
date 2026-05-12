import 'dart:async';
import 'dart:convert';
import 'package:isar/isar.dart';
import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';
import '../local/isar_models/isar_models.dart';
import '../../core/connectivity/connectivity_service.dart';
import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/activity.dart';
import '../../domain/repositories/activity_repository.dart';
import '../../domain/repositories/diary_repository.dart';
import 'sync_models.dart';

/// Sync engine with timestamp-based last-write-wins conflict resolution.
/// Uses a local queue of operations to replay when connectivity returns.
class SyncEngine {
  final Isar _isar;
  final ConnectivityService _connectivity;
  final ActivityRepository _activityRepo;
  final DiaryRepository _diaryRepo;
  final AppLogger _logger;

  Timer? _periodicSyncTimer;
  Timer? _retryTimer;
  StreamSubscription<bool>? _connectivitySubscription;
  bool _isSyncing = false;

  /// Stream of sync events for UI listeners.
  final StreamController<SyncEvent> _eventController =
      StreamController<SyncEvent>.broadcast();
  Stream<SyncEvent> get events => _eventController.stream;

  /// Current sync status snapshot.
  SyncStatusSnapshot get currentStatus => SyncStatusSnapshot(
    isSyncing: _isSyncing,
  );

  SyncEngine(
    this._isar,
    this._connectivity,
    this._activityRepo,
    this._diaryRepo,
    this._logger,
  ) {
    _initConnectivityListener();
  }

  void _initConnectivityListener() {
    _connectivitySubscription =
        _connectivity.onConnectivityChanged.listen((connected) {
      if (connected) {
        _logger.i('Connectivity restored. Starting sync...');
        synchronize();
      } else {
        _logger.i('Offline. Sync paused.');
      }
    });

    // Periodic sync when online
    _periodicSyncTimer = Timer.periodic(
      AppConfig.syncInterval,
      (_) => synchronize(),
    );
  }

  /// Main sync orchestration.
  Future<void> synchronize() async {
    if (_isSyncing) return;
    _isSyncing = true;
    _eventController.add(SyncEvent(
      type: 'started', timestamp: DateTime.now(),
    ));

    try {
      final isConnected = await _connectivity.isConnected;
      if (!isConnected) {
        _logger.i('Skipping sync: offline');
        _isSyncing = false;
        return;
      }

      await _processPendingOperations();
      await _pullFromCloud();

      _logger.i('Sync completed successfully');
      _eventController.add(SyncEvent(
        type: 'completed', timestamp: DateTime.now(),
      ));
    } catch (e, stackTrace) {
      _logger.e('Sync failed', e, stackTrace);
      _eventController.add(SyncEvent(
        type: 'error',
        message: e.toString(),
        timestamp: DateTime.now(),
      ));
    } finally {
      _isSyncing = false;
    }
  }

  /// Enqueue an operation for later sync.
  Future<void> enqueueOperation({
    required String entityType,
    required String entityLocalId,
    required String operation,
  }) async {
    await _isar.writeTxn(() async {
      await _isar.syncOperations.put(SyncOperation()
        ..entityType = entityType
        ..entityLocalId = entityLocalId
        ..operation = operation
        ..queuedAt = DateTime.now()
        ..status = 'pending'
        ..retryCount = 0);
    });
  }

  /// Get the count of pending operations.
  Future<int> getPendingCount() async {
    return _isar.syncOperations
        .filter()
        .statusEqualTo('pending')
        .count();
  }

  /// Get operations that failed permanently.
  Future<List<SyncOperation>> getFailedOperations() async {
    return _isar.syncOperations
        .filter()
        .statusEqualTo('failed')
        .findAll();
  }

  /// Retry a specific failed operation.
  Future<void> retryOperation(int operationId) async {
    final op = await _isar.syncOperations.get(operationId);
    if (op != null) {
      await _isar.writeTxn(() async {
        op.status = 'pending';
        op.retryCount = 0;
        op.lastError = null;
        await _isar.syncOperations.put(op);
      });
      await synchronize();
    }
  }

  // ── Private ──

  Future<void> _processPendingOperations() async {
    final pending = await _isar.syncOperations
        .filter()
        .statusEqualTo('pending')
        .sortByQueuedAt()
        .findAll();

    for (final op in pending) {
      try {
        await _isar.writeTxn(() async {
          op.status = 'in_progress';
          _isar.syncOperations.put(op);
        });

        await _executeOperation(op);

        await _isar.writeTxn(() async {
          op.status = 'completed';
          _isar.syncOperations.put(op);
        });
      } catch (e) {
        await _isar.writeTxn(() async {
          op.retryCount++;
          op.lastError = e.toString();
          if (op.retryCount >= AppConfig.syncRetryMaxAttempts) {
            op.status = 'failed';
            _logger.e('Operation ${op.id} permanently failed after ${op.retryCount} attempts');
          } else {
            op.status = 'pending';
            _scheduleRetry(op.retryCount);
          }
          _isar.syncOperations.put(op);
        });
        _logger.w('Operation ${op.id} failed (attempt ${op.retryCount}): $e');
      }
    }
  }

  Future<void> _executeOperation(SyncOperation op) async {
    switch (op.entityType) {
      case 'activity':
        await _syncActivity(op);
        break;
      case 'diary_entry':
        await _syncDiaryEntry(op);
        break;
      case 'diary_audio':
        await _syncDiaryAudio(op);
        break;
      default:
        throw Exception('Unknown entity type: ${op.entityType}');
    }
  }

  Future<void> _syncActivity(SyncOperation op) async {
    final local = await _isar.activityLocals
        .filter()
        .localIdEqualTo(op.entityLocalId)
        .findFirst();

    if (local == null) return;

    switch (op.operation) {
      case 'create':
        final activity = _mapLocalToDomain(local);
        final cloud = await _activityRepo.saveActivityCloud(activity);
        await _isar.writeTxn(() async {
          local.cloudId = cloud.id;
          local.syncStatus = 'synced';
          local.syncHash = _computeHash(cloud);
          await _isar.activityLocals.put(local);
        });
        break;
      case 'update':
        final activity = _mapLocalToDomain(local);
        final cloud = await _activityRepo.updateActivityCloud(activity);
        await _isar.writeTxn(() async {
          local.syncStatus = 'synced';
          local.syncHash = _computeHash(cloud);
          await _isar.activityLocals.put(local);
        });
        break;
      case 'delete':
        if (local.cloudId != null) {
          await _activityRepo.deleteActivityCloud(local.cloudId!);
        }
        await _isar.writeTxn(() async {
          await _isar.activityLocals.delete(local.id);
        });
        break;
    }
  }

  Future<void> _syncDiaryEntry(SyncOperation op) async {
    // Diary sync is only for backup-enabled entries
    final local = await _isar.diaryEntryLocals
        .filter()
        .localIdEqualTo(op.entityLocalId)
        .findFirst();

    if (local == null || !local.backupEnabled) return;

    // Diary sync pushes encrypted blobs — no cloud decryption
    // Implementation depends on SupabaseDiaryRepository.syncToCloud()
    await _diaryRepo.syncToCloud();

    await _isar.writeTxn(() async {
      local.syncStatus = 'synced';
      await _isar.diaryEntryLocals.put(local);
    });
  }

  Future<void> _syncDiaryAudio(SyncOperation op) async {
    // Audio sync handled by DiaryRepository
    await _diaryRepo.syncToCloud();
  }

  Future<void> _pullFromCloud() async {
    try {
      final locals = await _isar.activityLocals.where().findAll();
      final groupingIds = locals.map((a) => a.groupingId).toSet().toList();

      for (final groupingId in groupingIds) {
        final cloudActivities = await _activityRepo.fetchCloudActivities(groupingId);

        for (final cloud in cloudActivities) {
          if (cloud.id == null) continue;

          // Find local by cloudId
          final local = await _isar.activityLocals
              .filter()
              .cloudIdEqualTo(cloud.id!)
              .findFirst();

          if (local == null) {
            // New activity from cloud — save locally
            await _insertCloudActivity(cloud);
          } else {
            // Existing — check updatedAt for LWW
            final localUpdated = local.updatedAt ?? DateTime(2000);
            final cloudUpdated = cloud.updatedAt ?? DateTime(2000);
            final localHash = local.syncHash ?? '';
            final cloudHash = _computeHash(cloud.toJson());

            if (cloudUpdated.isAfter(localUpdated) && cloudHash != localHash) {
              // Cloud is newer — but local might have unsynced changes
              if (local.syncStatus == 'synced' || local.syncStatus == 'local') {
                // Local was previously synced and hasn't diverged → safe to update
                await _updateLocalFromCloud(local, cloud);
              } else {
                // Local has pending/conflict changes → mark conflict instead of overwriting
                await _isar.writeTxn(() async {
                  local.syncStatus = 'conflict';
                  await _isar.activityLocals.put(local);
                });
                _eventController.add(SyncEvent(
                  type: 'conflict',
                  message: 'Conflicto detectado en actividad',
                  timestamp: DateTime.now(),
                ));
              }
            } else if (localUpdated.isAfter(cloudUpdated) && cloudHash != localHash) {
              // Local is newer than cloud — mark as conflict if both have changes
              if (local.syncStatus == 'synced') {
                // Local was synced before, then diverged — conflict
                await _isar.writeTxn(() async {
                  local.syncStatus = 'conflict';
                  await _isar.activityLocals.put(local);
                });
              }
              // If local was never synced or pending, keep local version
            }
          }
        }
      }

      _logger.i('Pull from cloud completed');
    } catch (e) {
      _logger.w('Pull from cloud partial: $e');
    }
  }

  Future<void> _insertCloudActivity(Activity cloud) async {
    final newLocal = ActivityLocal()
      ..localId = cloud.id ?? const Uuid().v4()
      ..cloudId = cloud.id
      ..groupingId = cloud.groupingId
      ..userId = cloud.userId
      ..type = cloud.type
      ..date = cloud.date
      ..cycle = cloud.cycle
      ..sector = cloud.sector
      ..visitedName = cloud.visitedName
      ..condition = cloud.condition
      ..isNewHome = cloud.isNewHome
      ..prayerHeld = cloud.prayerHeld
      ..isExpansionCampaign = cloud.isExpansionCampaign
      ..teachers = cloud.teachers
      ..purpose = cloud.purpose
      ..numPersons = cloud.numPersons
      ..notes = cloud.notes
      ..createdBy = cloud.createdBy
      ..updatedBy = cloud.updatedBy
      ..syncStatus = 'synced'
      ..syncHash = _computeHash(cloud.toJson())
      ..version = cloud.version
      ..createdAt = cloud.createdAt
      ..updatedAt = cloud.updatedAt
      ..deletedAt = cloud.deletedAt;

    await _isar.writeTxn(() => _isar.activityLocals.put(newLocal));
  }

  Future<void> _updateLocalFromCloud(ActivityLocal local, Activity cloud) async {
    await _isar.writeTxn(() async {
      local.cloudId = cloud.id;
      local.type = cloud.type;
      local.date = cloud.date;
      local.cycle = cloud.cycle;
      local.sector = cloud.sector;
      local.visitedName = cloud.visitedName;
      local.condition = cloud.condition;
      local.isNewHome = cloud.isNewHome;
      local.prayerHeld = cloud.prayerHeld;
      local.isExpansionCampaign = cloud.isExpansionCampaign;
      local.teachers = cloud.teachers;
      local.purpose = cloud.purpose;
      local.numPersons = cloud.numPersons;
      local.notes = cloud.notes;
      local.updatedBy = cloud.updatedBy;
      local.syncStatus = 'synced';
      local.syncHash = _computeHash(cloud.toJson());
      local.version = cloud.version;
      local.updatedAt = cloud.updatedAt;
      await _isar.activityLocals.put(local);
    });
  }

  Activity _mapLocalToDomain(ActivityLocal local) {
    return Activity(
      id: local.cloudId,
      groupingId: local.groupingId,
      userId: local.userId,
      type: local.type,
      date: local.date,
      cycle: local.cycle,
      sector: local.sector,
      visitedName: local.visitedName,
      condition: local.condition,
      isNewHome: local.isNewHome,
      prayerHeld: local.prayerHeld,
      isExpansionCampaign: local.isExpansionCampaign,
      teachers: local.teachers ?? [],
      purpose: local.purpose,
      numPersons: local.numPersons,
      notes: local.notes,
      createdBy: local.createdBy,
      updatedBy: local.updatedBy,
      syncStatus: local.syncStatus,
      localId: local.localId,
      syncHash: local.syncHash,
      version: local.version,
      createdAt: local.createdAt,
      updatedAt: local.updatedAt,
      deletedAt: local.deletedAt,
    );
  }

  /// Compute a content hash for conflict detection.
  String _computeHash(dynamic obj) {
    final json = jsonEncode(obj is Map ? obj : {});
    return sha256.convert(utf8.encode(json)).toString().substring(0, 16);
  }

  /// Schedule a retry with exponential backoff.
  void _scheduleRetry(int retryCount) {
    _retryTimer?.cancel();
    final delay = _calculateBackoffDelay(retryCount);
    _logger.i('Scheduling retry #$retryCount in ${delay.inSeconds}s');
    _eventController.add(SyncEvent(
      type: 'retry', message: 'Retry #$retryCount in ${delay.inSeconds}s',
      timestamp: DateTime.now(),
    ));
    _retryTimer = Timer(delay, synchronize);
  }

  Duration _calculateBackoffDelay(int retryCount) {
    final exponential = AppConfig.syncRetryBaseDelay * (1 << retryCount);
    const maxDelay = Duration(seconds: 60);
    return exponential < maxDelay ? exponential : maxDelay;
  }

  void dispose() {
    _periodicSyncTimer?.cancel();
    _retryTimer?.cancel();
    _connectivitySubscription?.cancel();
  }
}
