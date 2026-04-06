import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/prediction.dart';

class FirebaseHistoryRemoteRepository {
  FirebaseHistoryRemoteRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  bool get canSync {
    final user = _auth.currentUser;
    return user != null && !user.isAnonymous;
  }

  CollectionReference<Map<String, dynamic>> _collection() {
    final user = _auth.currentUser;
    final uid = user?.uid;
    if (uid == null || user!.isAnonymous) {
      throw StateError('Cloud history requires email/password login.');
    }
    return _firestore.collection('users').doc(uid).collection('predictions');
  }

  Future<List<Prediction>> fetchLatestPredictions({int limit = 200}) async {
    final snapshot = await _collection()
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();

    return snapshot.docs
        .map((doc) {
          final data = Map<String, dynamic>.from(doc.data());
          final clientTimestamp = data['clientTimestamp']?.toString();
          if (clientTimestamp != null && clientTimestamp.isNotEmpty) {
            data['timestamp'] = clientTimestamp;
          }
          final ts = data['timestamp'];
          if (ts is Timestamp) {
            data['timestamp'] = ts.toDate().toUtc().toIso8601String();
          }
          return Prediction.fromMap(data);
        })
        .toList(growable: false);
  }

  Future<void> savePrediction(Prediction prediction) async {
    await _collection().add({
      'predictedClass': prediction.predictedClass,
      'confidence': prediction.confidence,
      'topK': prediction.topK.map((item) => item.toMap()).toList(),
      'modelVersion': prediction.modelVersion,
      'timestamp': FieldValue.serverTimestamp(),
      'clientTimestamp': prediction.timestamp.toUtc().toIso8601String(),
      'deviceInfo': prediction.deviceInfo,
    });
  }
}
