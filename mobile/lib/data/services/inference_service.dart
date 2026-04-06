import 'dart:io';
import 'dart:math' as math;

import 'package:tflite_flutter/tflite_flutter.dart';

import '../../core/utils/image_preprocess.dart';
import '../../core/utils/prediction_utils.dart';
import '../../domain/entities/prediction.dart';
import 'model_update_service.dart';

class InferenceService {
  Interpreter? _interpreter;
  List<String> _labels = const [];
  ModelRuntimeFiles? _runtime;
  List<int> _outputShape = const [1, 4];

  Future<void> loadRuntime(ModelRuntimeFiles runtime) async {
    if (_runtime?.version == runtime.version && _interpreter != null) {
      return;
    }

    _runtime = runtime;
    _interpreter?.close();
    _interpreter = Interpreter.fromFile(runtime.modelFile);
    _outputShape = _interpreter!.getOutputTensor(0).shape;

    final labelsRaw = await runtime.labelsFile.readAsLines();
    _labels = labelsRaw
        .where((line) => line.trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<Prediction> classifyImage(File file) async {
    final interpreter = _interpreter;
    final runtime = _runtime;
    if (interpreter == null || runtime == null) {
      throw StateError('Model not loaded.');
    }

    final bytes = await file.readAsBytes();
    final resized = decodeAndResizeImage(
      bytes: bytes,
      inputSize: runtime.inputSize,
    );
    final input = buildInputTensor(image: resized);

    final classes = _outputShape.length > 1
        ? _outputShape.last
        : (_labels.isNotEmpty ? _labels.length : 4);
    final output = List.generate(1, (_) => List.filled(classes, 0.0));
    interpreter.run(input, output);

    final raw = output.first.cast<double>();
    final probs = _sanitizeProbabilities(raw);
    final top = topKPredictions(probabilities: probs, labels: _labels, k: 3);

    final predicted = top.isNotEmpty
        ? top.first
        : PredictionLabelScore(label: 'unknown', score: 0);

    return Prediction(
      predictedClass: predicted.label,
      confidence: predicted.score,
      topK: top,
      modelVersion: runtime.version,
      timestamp: DateTime.now().toUtc(),
      deviceInfo: 'android',
    );
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }

  List<double> _sanitizeProbabilities(List<double> raw) {
    if (raw.isEmpty) {
      return const [1.0];
    }

    final finite = raw.map((v) => v.isFinite && v >= 0 ? v : 0.0).toList();
    final sum = finite.fold<double>(0.0, (a, b) => a + b);
    if (sum > 0) {
      return finite.map((v) => v / sum).toList(growable: false);
    }

    final uniform = 1.0 / math.max(1, finite.length);
    return List<double>.filled(finite.length, uniform, growable: false);
  }
}
