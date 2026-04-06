import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_leaf_disease_detector/core/utils/prediction_utils.dart';

void main() {
  test('topKPredictions returns descending scores with labels', () {
    final result = topKPredictions(
      probabilities: [0.12, 0.67, 0.11, 0.10],
      labels: ['healthy', 'blight', 'spot', 'smut'],
      k: 3,
    );

    expect(result.length, 3);
    expect(result[0].label, 'blight');
    expect(result[1].label, 'healthy');
    expect(result[2].label, 'spot');
  });
}
