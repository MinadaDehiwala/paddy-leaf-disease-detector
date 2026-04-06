import '../../data/models/model_manifest.dart';

bool isValidSha256(String value) {
  final trimmed = value.trim();
  final pattern = RegExp(r'^[a-f0-9]{64}$');
  return pattern.hasMatch(trimmed);
}

bool isManifestUsable(ModelManifest manifest) {
  if (manifest.version.trim().isEmpty) return false;
  if (manifest.modelPath.trim().isEmpty) return false;
  if (manifest.labelsPath.trim().isEmpty) return false;
  if (manifest.inputSize <= 0) return false;
  if (!isValidSha256(manifest.modelSha256)) return false;
  if (!isValidSha256(manifest.labelsSha256)) return false;
  return true;
}

bool checksumPairMatches({
  required String modelActual,
  required String modelExpected,
  required String labelsActual,
  required String labelsExpected,
}) {
  return modelActual == modelExpected && labelsActual == labelsExpected;
}
