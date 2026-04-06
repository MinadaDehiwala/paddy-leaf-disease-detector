import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/prediction.dart';
import '../../domain/repositories/history_repository.dart';

class FirebaseHistoryRepository implements HistoryRepository {
  FirebaseHistoryRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _collection() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('User not authenticated.');
    }
    return _firestore.collection('users').doc(uid).collection('predictions');
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<void> syncPending() async {}

  @override
  Future<int> pendingSyncCount() async => 0;

  @override
  Stream<List<Prediction>> streamPredictions() {
    return _collection().orderBy('timestamp', descending: true).snapshots().map(
      (snapshot) {
        return snapshot.docs.map((doc) {
          final data = Map<String, dynamic>.from(doc.data());
          final ts = data['timestamp'];
          if (ts is Timestamp) {
            data['timestamp'] = ts.toDate().toUtc().toIso8601String();
          }
          return Prediction.fromMap(data);
        }).toList();
      },
    );
  }

  @override
  Future<void> savePrediction(Prediction prediction) async {
    await _collection().add({
      'predictedClass': prediction.predictedClass,
      'confidence': prediction.confidence,
      'topK': prediction.topK.map((item) => item.toMap()).toList(),
      'modelVersion': prediction.modelVersion,
      'timestamp': FieldValue.serverTimestamp(),
      'deviceInfo': prediction.deviceInfo,
    });
  }
}
