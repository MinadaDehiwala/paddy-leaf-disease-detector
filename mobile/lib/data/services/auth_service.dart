import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  AuthService.offline() : _auth = null;

  final FirebaseAuth? _auth;

  User? get currentUser => _auth?.currentUser;

  Stream<User?> authStateChanges() {
    final auth = _auth;
    if (auth == null) {
      return Stream<User?>.value(null);
    }
    return auth.authStateChanges();
  }

  Future<User> signInAnonymously() async {
    final auth = _auth;
    if (auth == null) {
      throw StateError('Firebase auth is unavailable in offline mode.');
    }

    final current = auth.currentUser;
    if (current != null) {
      return current;
    }
    final credential = await auth.signInAnonymously();
    final user = credential.user;
    if (user == null) {
      throw StateError('Anonymous sign in failed.');
    }
    return user;
  }

  Future<User> signUp({required String email, required String password}) async {
    final auth = _auth;
    if (auth == null) {
      throw StateError('Firebase auth is unavailable in offline mode.');
    }
    final cred = await auth
        .createUserWithEmailAndPassword(email: email.trim(), password: password)
        .timeout(
          const Duration(seconds: 20),
          onTimeout: () => throw TimeoutException(
            'Sign-up timed out. Check connection and try again.',
          ),
        );
    final user = cred.user;
    if (user == null) {
      throw StateError('Sign up failed.');
    }
    return user;
  }

  Future<User> signIn({required String email, required String password}) async {
    final auth = _auth;
    if (auth == null) {
      throw StateError('Firebase auth is unavailable in offline mode.');
    }
    final cred = await auth
        .signInWithEmailAndPassword(email: email.trim(), password: password)
        .timeout(
          const Duration(seconds: 20),
          onTimeout: () => throw TimeoutException(
            'Login timed out. Check connection and try again.',
          ),
        );
    final user = cred.user;
    if (user == null) {
      throw StateError('Login failed.');
    }
    return user;
  }

  Future<void> signOut() async {
    final auth = _auth;
    if (auth == null) {
      return;
    }
    await auth.signOut();
  }

  bool get isAvailable => _auth != null;
  bool get isSignedIn => _auth?.currentUser != null;
  bool get isAnonymous => _auth?.currentUser?.isAnonymous ?? false;

  static String friendlyError(Object error) {
    if (error is TimeoutException) {
      return error.message ?? 'Request timed out. Please try again.';
    }
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'Invalid email address.';
        case 'invalid-credential':
        case 'invalid-login-credentials':
        case 'wrong-password':
        case 'user-not-found':
          return 'Invalid email or password.';
        case 'email-already-in-use':
          return 'This email is already registered.';
        case 'weak-password':
          return 'Password is too weak. Use at least 6 characters.';
        case 'network-request-failed':
          return 'Network error. Check internet and try again.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait and try again.';
      }
      return error.message ?? 'Authentication failed (${error.code}).';
    }
    return error.toString();
  }
}
