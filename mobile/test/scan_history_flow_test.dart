import 'dart:async';
import 'dart:io';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_leaf_disease_detector/core/app_state.dart';
import 'package:paddy_leaf_disease_detector/data/models/model_manifest.dart';
import 'package:paddy_leaf_disease_detector/data/services/auth_service.dart';
import 'package:paddy_leaf_disease_detector/data/services/inference_service.dart';
import 'package:paddy_leaf_disease_detector/data/services/model_update_service.dart';
import 'package:paddy_leaf_disease_detector/domain/entities/prediction.dart';
import 'package:paddy_leaf_disease_detector/domain/repositories/history_repository.dart';
import 'package:paddy_leaf_disease_detector/domain/repositories/model_manifest_repository.dart';
import 'package:paddy_leaf_disease_detector/features/history/history_screen.dart';
import 'package:paddy_leaf_disease_detector/features/scan/scan_screen.dart';
import 'package:provider/provider.dart';

class FakeAuthService extends AuthService {
  FakeAuthService()
    : super(
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(isAnonymous: true, uid: 'test-user'),
        ),
      );
}

class FakeHistoryRepository implements HistoryRepository {
  final List<Prediction> _items = [];
  final StreamController<List<Prediction>> _controller =
      StreamController.broadcast();
  int saveCalls = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> syncPending() async {}

  @override
  Future<int> pendingSyncCount() async => 0;

  @override
  Stream<List<Prediction>> streamPredictions() async* {
    yield List.unmodifiable(_items);
    yield* _controller.stream;
  }

  @override
  Future<void> savePrediction(Prediction prediction) async {
    saveCalls += 1;
    _items.insert(0, prediction);
    _controller.add(List.unmodifiable(_items));
  }

  void seed(List<Prediction> predictions) {
    _items
      ..clear()
      ..addAll(predictions);
    _controller.add(List.unmodifiable(_items));
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}

class FakeManifestRepository implements ModelManifestRepository {
  @override
  Future<ModelManifest?> fetchLatestManifest() async => null;
}

class FakeModelUpdateService extends ModelUpdateService {
  FakeModelUpdateService()
    : super(
        manifestRepository: FakeManifestRepository(),
        storage: MockFirebaseStorage(),
      );

  @override
  Future<ModelRuntimeFiles> prepareModel() async {
    return ModelRuntimeFiles(
      version: 'test',
      modelFile: File('/tmp/model.tflite'),
      labelsFile: File('/tmp/labels.txt'),
      inputSize: 224,
    );
  }
}

class FakeInferenceService extends InferenceService {
  @override
  Future<void> loadRuntime(ModelRuntimeFiles runtime) async {}

  @override
  Future<Prediction> classifyImage(File file) async {
    return Prediction(
      predictedClass: 'bacterial_blight',
      confidence: 0.93,
      topK: [
        PredictionLabelScore(label: 'bacterial_blight', score: 0.93),
        PredictionLabelScore(label: 'brown_spot', score: 0.04),
        PredictionLabelScore(label: 'leaf_smut', score: 0.03),
      ],
      modelVersion: 'v-test',
      timestamp: DateTime.utc(2026, 1, 1),
      deviceInfo: 'android-test',
    );
  }
}

class TestAppState extends AppState {
  TestAppState({
    required super.authService,
    required super.historyRepository,
    required super.modelUpdateService,
    required super.inferenceService,
    required this.predictionToEmit,
  }) : _historyRepositoryRef = historyRepository;

  final HistoryRepository _historyRepositoryRef;
  final Prediction predictionToEmit;

  @override
  Future<void> classifySelectedImage() async {
    isPredicting = true;
    error = null;
    notifyListeners();

    latestPrediction = predictionToEmit;
    currentModelVersion = predictionToEmit.modelVersion;
    await _historyRepositoryRef.savePrediction(predictionToEmit);

    isPredicting = false;
    notifyListeners();
  }
}

void main() {
  testWidgets('scan flow renders prediction and saves to history', (
    tester,
  ) async {
    final historyRepository = FakeHistoryRepository();
    final state = TestAppState(
      authService: FakeAuthService(),
      historyRepository: historyRepository,
      modelUpdateService: FakeModelUpdateService(),
      inferenceService: FakeInferenceService(),
      predictionToEmit: Prediction(
        predictedClass: 'bacterial_blight',
        confidence: 0.93,
        topK: [
          PredictionLabelScore(label: 'bacterial_blight', score: 0.93),
          PredictionLabelScore(label: 'brown_spot', score: 0.04),
          PredictionLabelScore(label: 'leaf_smut', score: 0.03),
        ],
        modelVersion: 'v-test',
        timestamp: DateTime.utc(2026, 1, 1),
        deviceInfo: 'android-test',
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: ScanScreen()),
      ),
    );

    await tester.tap(find.text('Detect Disease'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('Prediction: bacterial_blight'), findsOneWidget);
    expect(historyRepository.saveCalls, 1);
    await historyRepository.dispose();
  });

  testWidgets('history screen shows saved prediction rows', (tester) async {
    final historyRepository = FakeHistoryRepository();
    historyRepository.seed([
      Prediction(
        predictedClass: 'brown_spot',
        confidence: 0.88,
        topK: [PredictionLabelScore(label: 'brown_spot', score: 0.88)],
        modelVersion: 'v1',
        timestamp: DateTime.utc(2026, 1, 1),
        deviceInfo: 'android',
      ),
    ]);

    final state = TestAppState(
      authService: FakeAuthService(),
      historyRepository: historyRepository,
      modelUpdateService: FakeModelUpdateService(),
      inferenceService: FakeInferenceService(),
      predictionToEmit: Prediction(
        predictedClass: 'brown_spot',
        confidence: 0.88,
        topK: [PredictionLabelScore(label: 'brown_spot', score: 0.88)],
        modelVersion: 'v1',
        timestamp: DateTime.utc(2026, 1, 1),
        deviceInfo: 'android',
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('brown_spot'), findsOneWidget);
    expect(find.text('v1'), findsOneWidget);
    await historyRepository.dispose();
  });
}
