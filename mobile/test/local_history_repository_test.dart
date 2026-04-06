import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_leaf_disease_detector/data/repositories/local_history_repository.dart';
import 'package:paddy_leaf_disease_detector/domain/entities/prediction.dart';
import 'package:shared_preferences/shared_preferences.dart';

Prediction _samplePrediction(int seed) {
  return Prediction(
    predictedClass: 'class_$seed',
    confidence: 0.9,
    topK: [PredictionLabelScore(label: 'class_$seed', score: 0.9)],
    modelVersion: 'v1',
    timestamp: DateTime.utc(2026, 1, 1, 0, 0, seed),
    deviceInfo: 'android-test',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('local history repository caches and restores predictions', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = LocalHistoryRepository();

    await repository.initialize();
    await repository.saveLocalPrediction(_samplePrediction(1));

    final items = await repository.streamPredictions().first;
    expect(items.length, 1);
    expect(items.first.predictedClass, 'class_1');

    final reloaded = LocalHistoryRepository();
    await reloaded.initialize();
    final reloadedItems = await reloaded.streamPredictions().first;
    expect(reloadedItems.length, 1);
    expect(reloadedItems.first.predictedClass, 'class_1');
  });

  test('local history repository tracks pending sync queue', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = LocalHistoryRepository();

    await repository.initialize();
    await repository.addPendingPrediction(_samplePrediction(2));
    await repository.addPendingPrediction(_samplePrediction(3));

    expect(repository.pendingCount(), 2);

    final pending = repository.pendingPredictions();
    await repository.removeSyncedPredictions([pending.first]);
    expect(repository.pendingCount(), 1);
  });
}
