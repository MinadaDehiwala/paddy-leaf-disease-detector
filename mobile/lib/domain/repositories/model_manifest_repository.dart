import '../../data/models/model_manifest.dart';

abstract class ModelManifestRepository {
  Future<ModelManifest?> fetchLatestManifest();
}
