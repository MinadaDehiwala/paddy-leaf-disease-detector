import 'package:cloud_firestore/cloud_firestore.dart';

import '../../data/models/model_manifest.dart';
import '../../domain/repositories/model_manifest_repository.dart';

class FirebaseModelManifestRepository implements ModelManifestRepository {
  FirebaseModelManifestRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<ModelManifest?> fetchLatestManifest() async {
    final snapshot = await _firestore
        .collection('config')
        .doc('model_current')
        .get();
    final data = snapshot.data();
    if (data == null) {
      return null;
    }
    return ModelManifest.fromMap(data);
  }
}
