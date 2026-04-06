import '../entities/prediction.dart';

abstract class HistoryRepository {
  Future<void> initialize() async {}
  Future<void> syncPending() async {}
  Future<int> pendingSyncCount() async => 0;
  Stream<List<Prediction>> streamPredictions();
  Future<void> savePrediction(Prediction prediction);
}
