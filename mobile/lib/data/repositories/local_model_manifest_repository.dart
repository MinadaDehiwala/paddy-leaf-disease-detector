import '../../data/models/model_manifest.dart';
import '../../domain/repositories/model_manifest_repository.dart';

class LocalModelManifestRepository implements ModelManifestRepository {
  @override
  Future<ModelManifest?> fetchLatestManifest() async => null;
}
