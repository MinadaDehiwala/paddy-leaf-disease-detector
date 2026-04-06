class PredictionLabelScore {
  PredictionLabelScore({required this.label, required this.score});

  final String label;
  final double score;

  Map<String, dynamic> toMap() => {'label': label, 'score': score};

  factory PredictionLabelScore.fromMap(Map<String, dynamic> map) {
    return PredictionLabelScore(
      label: map['label'] as String,
      score: (map['score'] as num).toDouble(),
    );
  }
}

class Prediction {
  Prediction({
    required this.predictedClass,
    required this.confidence,
    required this.topK,
    required this.modelVersion,
    required this.timestamp,
    required this.deviceInfo,
  });

  final String predictedClass;
  final double confidence;
  final List<PredictionLabelScore> topK;
  final String modelVersion;
  final DateTime timestamp;
  final String deviceInfo;

  Map<String, dynamic> toMap() => {
    'predictedClass': predictedClass,
    'confidence': confidence,
    'topK': topK.map((item) => item.toMap()).toList(),
    'modelVersion': modelVersion,
    'timestamp': timestamp.toUtc(),
    'deviceInfo': deviceInfo,
  };

  factory Prediction.fromMap(Map<String, dynamic> map) {
    final topKRaw = (map['topK'] as List<dynamic>? ?? const []);
    return Prediction(
      predictedClass: map['predictedClass'] as String,
      confidence: (map['confidence'] as num).toDouble(),
      topK: topKRaw
          .map(
            (item) => PredictionLabelScore.fromMap(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      modelVersion: map['modelVersion'] as String,
      timestamp:
          DateTime.tryParse(map['timestamp']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      deviceInfo: map['deviceInfo']?.toString() ?? 'unknown',
    );
  }
}
