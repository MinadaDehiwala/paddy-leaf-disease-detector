class ModelManifest {
  ModelManifest({
    required this.version,
    required this.modelPath,
    required this.labelsPath,
    required this.modelSha256,
    required this.labelsSha256,
    required this.inputSize,
  });

  final String version;
  final String modelPath;
  final String labelsPath;
  final String modelSha256;
  final String labelsSha256;
  final int inputSize;

  factory ModelManifest.fromMap(Map<String, dynamic> map) {
    return ModelManifest(
      version: map['version']?.toString() ?? 'v1',
      modelPath: map['modelPath']?.toString() ?? '',
      labelsPath: map['labelsPath']?.toString() ?? '',
      modelSha256: map['modelSha256']?.toString() ?? '',
      labelsSha256: map['labelsSha256']?.toString() ?? '',
      inputSize: (map['inputSize'] as num?)?.toInt() ?? 224,
    );
  }
}
