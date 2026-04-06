import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_leaf_disease_detector/data/services/auth_service.dart';

void main() {
  test('offline auth service rejects email sign in', () async {
    final service = AuthService.offline();
    expect(
      () => service.signIn(email: 'user@example.com', password: 'secret123'),
      throwsStateError,
    );
  });

  test('anonymous sign-in sets anonymous user', () async {
    final auth = MockFirebaseAuth(signedIn: false);
    final service = AuthService(auth: auth);

    final user = await service.signInAnonymously();

    expect(user.isAnonymous, isTrue);
    expect(service.isAnonymous, isTrue);
    expect(service.currentUser, isNotNull);
  });

  test('email/password sign-up then sign-out updates state', () async {
    final auth = MockFirebaseAuth(signedIn: false);
    final service = AuthService(auth: auth);

    final user = await service.signUp(
      email: 'qa1@example.com',
      password: 'ChangeMe123!',
    );
    expect(user.email, 'qa1@example.com');
    expect(service.isSignedIn, isTrue);
    expect(service.isAnonymous, isFalse);

    await service.signOut();
    expect(service.isSignedIn, isFalse);
    expect(service.currentUser, isNull);
  });
}
