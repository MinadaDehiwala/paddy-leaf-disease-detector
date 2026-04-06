import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_leaf_disease_detector/data/repositories/firebase_history_remote_repository.dart';
import 'package:paddy_leaf_disease_detector/data/repositories/local_history_repository.dart';
import 'package:paddy_leaf_disease_detector/data/repositories/offline_first_history_repository.dart';
import 'package:paddy_leaf_disease_detector/domain/entities/prediction.dart';
import 'package:shared_preferences/shared_preferences.dart';

Prediction _samplePrediction() {
  return Prediction(
    predictedClass: 'brown_spot',
    confidence: 0.88,
    topK: [PredictionLabelScore(label: 'brown_spot', score: 0.88)],
    modelVersion: 'v-test',
    timestamp: DateTime.utc(2026, 4, 6, 3, 0),
    deviceInfo: 'test-device',
  );
}

void main() {
  test('guest mode keeps history local and skips remote writes', () async {
    SharedPreferences.setMockInitialValues({});
    final firestore = FakeFirebaseFirestore();
    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'guest-uid', isAnonymous: true),
    );

    final local = LocalHistoryRepository();
    final remote = FirebaseHistoryRemoteRepository(
      firestore: firestore,
      auth: auth,
    );
    final repository = OfflineFirstHistoryRepository(
      localRepository: local,
      remoteRepository: remote,
    );

    await repository.initialize();
    await repository.savePrediction(_samplePrediction());

    final docs = await firestore
        .collection('users')
        .doc('guest-uid')
        .collection('predictions')
        .get();

    expect(remote.canSync, isFalse);
    expect(docs.docs.length, 0);
    expect(await repository.pendingSyncCount(), 0);
  });

  test('email login mode writes history to Firestore', () async {
    SharedPreferences.setMockInitialValues({});
    final firestore = FakeFirebaseFirestore();
    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(
        uid: 'user-uid',
        email: 'qa.user@example.com',
        isAnonymous: false,
      ),
    );

    final local = LocalHistoryRepository();
    final remote = FirebaseHistoryRemoteRepository(
      firestore: firestore,
      auth: auth,
    );
    final repository = OfflineFirstHistoryRepository(
      localRepository: local,
      remoteRepository: remote,
    );

    await repository.initialize();
    await repository.savePrediction(_samplePrediction());

    final docs = await firestore
        .collection('users')
        .doc('user-uid')
        .collection('predictions')
        .get();

    expect(remote.canSync, isTrue);
    expect(docs.docs.length, 1);
    expect(await repository.pendingSyncCount(), 0);
  });
}
