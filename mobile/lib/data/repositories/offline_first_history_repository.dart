import '../../domain/entities/prediction.dart';
import '../../domain/repositories/history_repository.dart';
import 'firebase_history_remote_repository.dart';
import 'local_history_repository.dart';

class OfflineFirstHistoryRepository implements HistoryRepository {
  OfflineFirstHistoryRepository({
    required LocalHistoryRepository localRepository,
    FirebaseHistoryRemoteRepository? remoteRepository,
  }) : _localRepository = localRepository,
       _remoteRepository = remoteRepository;

  final LocalHistoryRepository _localRepository;
  final FirebaseHistoryRemoteRepository? _remoteRepository;

  bool get _canUseRemote => _remoteRepository != null && _remoteRepository.canSync;

  @override
  Future<void> initialize() async {
    await _localRepository.initialize();

    if (!_canUseRemote) {
      return;
    }

    try {
      final remote = await _remoteRepository!.fetchLatestPredictions();
      await _localRepository.mergeRemotePredictions(remote);
      await syncPending();
    } catch (_) {
      // Stay offline-first; local cache remains available.
    }
  }

  @override
  Stream<List<Prediction>> streamPredictions() {
    return _localRepository.streamPredictions();
  }

  @override
  Future<void> savePrediction(Prediction prediction) async {
    await _localRepository.saveLocalPrediction(prediction);

    if (_remoteRepository == null) {
      return;
    }

    if (!_canUseRemote) {
      // Guest mode stays local-only by design.
      return;
    }

    try {
      await _remoteRepository.savePrediction(prediction);
    } catch (_) {
      await _localRepository.addPendingPrediction(prediction);
    }
  }

  @override
  Future<void> syncPending() async {
    if (!_canUseRemote) {
      return;
    }
    final remote = _remoteRepository!;

    final pending = _localRepository.pendingPredictions();
    if (pending.isEmpty) {
      return;
    }

    final synced = <Prediction>[];
    for (final prediction in pending) {
      try {
        await remote.savePrediction(prediction);
        synced.add(prediction);
      } catch (_) {
        break;
      }
    }
    await _localRepository.removeSyncedPredictions(synced);
  }

  @override
  Future<int> pendingSyncCount() async => _localRepository.pendingCount();
}
