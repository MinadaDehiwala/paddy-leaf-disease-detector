import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_leaf_disease_detector/core/utils/model_manifest_utils.dart';
import 'package:paddy_leaf_disease_detector/data/models/model_manifest.dart';

void main() {
  group('model manifest validation', () {
    test('accepts complete manifest', () {
      final manifest = ModelManifest(
        version: 'v2',
        modelPath: 'models/v2/model.tflite',
        labelsPath: 'models/v2/labels.txt',
        modelSha256: 'a' * 64,
        labelsSha256: 'b' * 64,
        inputSize: 224,
      );

      expect(isManifestUsable(manifest), isTrue);
    });

    test('rejects invalid hashes', () {
      final manifest = ModelManifest(
        version: 'v2',
        modelPath: 'models/v2/model.tflite',
        labelsPath: 'models/v2/labels.txt',
        modelSha256: 'short',
        labelsSha256: 'also-short',
        inputSize: 224,
      );

      expect(isManifestUsable(manifest), isFalse);
    });

    test('checksum pair matching works', () {
      expect(
        checksumPairMatches(
          modelActual: 'a' * 64,
          modelExpected: 'a' * 64,
          labelsActual: 'b' * 64,
          labelsExpected: 'b' * 64,
        ),
        isTrue,
      );

      expect(
        checksumPairMatches(
          modelActual: 'a' * 64,
          modelExpected: 'c' * 64,
          labelsActual: 'b' * 64,
          labelsExpected: 'b' * 64,
        ),
        isFalse,
      );
    });
  });
}
