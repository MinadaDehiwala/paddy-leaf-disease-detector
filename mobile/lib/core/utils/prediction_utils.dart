import '../../domain/entities/prediction.dart';

List<PredictionLabelScore> topKPredictions({
  required List<double> probabilities,
  required List<String> labels,
  int k = 3,
}) {
  final indexed = List.generate(
    probabilities.length,
    (i) => MapEntry(i, probabilities[i]),
  )..sort((a, b) => b.value.compareTo(a.value));

  return indexed
      .take(k)
      .map((entry) {
        final label = entry.key < labels.length
            ? labels[entry.key]
            : 'class_${entry.key}';
        return PredictionLabelScore(label: label, score: entry.value);
      })
      .toList(growable: false);
}
