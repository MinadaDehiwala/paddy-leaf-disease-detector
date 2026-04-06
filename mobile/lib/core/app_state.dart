import 'dart:io';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../data/services/auth_service.dart';
import '../data/services/inference_service.dart';
import '../data/services/model_update_service.dart';
import '../domain/entities/prediction.dart';
import '../domain/repositories/history_repository.dart';

class AppState extends ChangeNotifier {
  AppState({
    required AuthService authService,
    required HistoryRepository historyRepository,
    required ModelUpdateService modelUpdateService,
    required InferenceService inferenceService,
  }) : _authService = authService,
       _historyRepository = historyRepository,
       _modelUpdateService = modelUpdateService,
       _inferenceService = inferenceService;

  final AuthService _authService;
  final HistoryRepository _historyRepository;
  final ModelUpdateService _modelUpdateService;
  final InferenceService _inferenceService;

  final ImagePicker _picker = ImagePicker();
  StreamSubscription<User?>? _authSubscription;

  bool isInitializing = false;
  bool isPredicting = false;
  String? error;
  String? authError;
  String? initializationError;
  File? selectedImage;
  Prediction? latestPrediction;
  String currentModelVersion = 'unknown';
  bool isModelLoaded = false;
  bool isAuthenticated = false;
  bool isAnonymous = false;
  bool hasInitialized = false;
  String? userEmail;
  String? userId;
  int pendingSyncItems = 0;

  Stream<List<Prediction>> get historyStream =>
      _historyRepository.streamPredictions();

  Future<void> initialize() async {
    isInitializing = true;
    error = null;
    authError = null;
    initializationError = null;
    isModelLoaded = false;
    currentModelVersion = 'unknown';
    notifyListeners();

    try {
      _setUser(_authService.currentUser);
      await _authSubscription?.cancel();
      _authSubscription = _authService.authStateChanges().listen((user) async {
        if (!hasInitialized || isInitializing) {
          return;
        }
        final changed = _setUser(user);
        if (!changed) {
          return;
        }
        await _refreshHistoryForCurrentAuth();
      });

      final runtime = await _modelUpdateService.prepareModel();
      try {
        await _inferenceService.loadRuntime(runtime);
        currentModelVersion = runtime.version;
        isModelLoaded = true;
        initializationError = null;
      } catch (runtimeError) {
        final fallback = await _modelUpdateService.prepareBundledFallback(
          clearCachedVersion: true,
        );
        await _inferenceService.loadRuntime(fallback);
        currentModelVersion = fallback.version;
        isModelLoaded = true;
        initializationError = null;
        debugPrint(
          'Primary model failed to load ($runtimeError). '
          'Recovered with bundled model.',
        );
      }

      await _historyRepository.initialize();
      await _historyRepository.syncPending();
      pendingSyncItems = await _historyRepository.pendingSyncCount();
    } catch (e) {
      initializationError = 'Initialization failed: $e';
      error = initializationError;
      debugPrint(initializationError);
    } finally {
      isInitializing = false;
      hasInitialized = true;
      notifyListeners();
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    authError = null;
    notifyListeners();
    try {
      final user = await _authService.signIn(email: email, password: password);
      _setUser(user);
      await _refreshHistoryForCurrentAuth();
    } catch (e) {
      authError = AuthService.friendlyError(e);
      debugPrint('Login failed: $e');
      notifyListeners();
    }
  }

  Future<void> signUp({required String email, required String password}) async {
    authError = null;
    notifyListeners();
    try {
      final user = await _authService.signUp(email: email, password: password);
      _setUser(user);
      await _refreshHistoryForCurrentAuth();
    } catch (e) {
      authError = AuthService.friendlyError(e);
      debugPrint('Sign up failed: $e');
      notifyListeners();
    }
  }

  Future<void> continueAsGuest() async {
    authError = null;
    notifyListeners();
    try {
      final user = await _authService.signInAnonymously();
      _setUser(user);
      await _refreshHistoryForCurrentAuth();
    } catch (e) {
      authError = AuthService.friendlyError(e);
      debugPrint('Guest sign-in failed: $e');
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    try {
      await _authService.signOut();
      _setUser(null);
      await _refreshHistoryForCurrentAuth();
    } catch (e) {
      authError = 'Sign out failed: $e';
      notifyListeners();
    }
  }

  Future<void> pickFromGallery() async {
    await _pick(ImageSource.gallery);
  }

  Future<void> pickFromCamera() async {
    await _pick(ImageSource.camera);
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 92);
      if (file == null) return;
      selectedImage = File(file.path);
      latestPrediction = null;
      // Preserve startup/model-init errors for visibility.
      error = initializationError;
      notifyListeners();
    } catch (e) {
      error = 'Image selection failed: $e';
      notifyListeners();
    }
  }

  Future<void> classifySelectedImage() async {
    final file = selectedImage;
    if (file == null) {
      error = 'Please select a leaf image first.';
      notifyListeners();
      return;
    }

    if (!isModelLoaded) {
      error =
          initializationError ??
          'Model runtime is not ready. Restart app and wait for initialization.';
      notifyListeners();
      return;
    }

    isPredicting = true;
    error = null;
    notifyListeners();

    try {
      Prediction prediction;
      try {
        prediction = await _inferenceService.classifyImage(file);
      } catch (e) {
        // Runtime model errors are recoverable: reset to bundled model and retry once.
        if (!_looksLikeModelRuntimeError(e)) {
          rethrow;
        }
        final fallback = await _modelUpdateService.prepareBundledFallback(
          clearCachedVersion: true,
        );
        await _inferenceService.loadRuntime(fallback);
        currentModelVersion = fallback.version;
        isModelLoaded = true;
        prediction = await _inferenceService.classifyImage(file);
      }

      latestPrediction = prediction;
      currentModelVersion = prediction.modelVersion;
      await _historyRepository.savePrediction(prediction);
      if (canUseCloudHistory) {
        await _historyRepository.syncPending();
      }
      pendingSyncItems = await _historyRepository.pendingSyncCount();
    } catch (e) {
      error = e.toString();
    } finally {
      isPredicting = false;
      notifyListeners();
    }
  }

  Future<void> retryInitialization() async {
    await initialize();
  }

  bool _looksLikeModelRuntimeError(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('interpreter') ||
        msg.contains('model not loaded') ||
        msg.contains('unable to create') ||
        msg.contains('tensor');
  }

  Future<void> syncNow() async {
    if (!canUseCloudHistory) {
      error = 'Cloud history requires email/password login.';
      notifyListeners();
      return;
    }
    try {
      await _historyRepository.syncPending();
      pendingSyncItems = await _historyRepository.pendingSyncCount();
      error = null;
    } catch (e) {
      error = e.toString();
    } finally {
      notifyListeners();
    }
  }

  bool get canUseCloudHistory => isAuthenticated && !isAnonymous;

  void clearAuthError() {
    authError = null;
    notifyListeners();
  }

  bool _setUser(User? user) {
    final oldAnonymous = isAnonymous;
    final oldAuthenticated = isAuthenticated;
    final oldEmail = userEmail;
    final oldUserId = userId;

    final hasUser = user != null;
    final anon = hasUser ? user.isAnonymous : false;
    isAnonymous = anon;
    isAuthenticated = hasUser && !anon;
    userEmail = hasUser ? user.email : null;
    userId = hasUser ? user.uid : null;
    final changed =
        oldAnonymous != isAnonymous ||
        oldAuthenticated != isAuthenticated ||
        oldEmail != userEmail ||
        oldUserId != userId;
    if (changed) {
      notifyListeners();
    }
    return changed;
  }

  Future<void> _refreshHistoryForCurrentAuth() async {
    await _historyRepository.initialize();
    if (canUseCloudHistory) {
      await _historyRepository.syncPending();
    }
    pendingSyncItems = await _historyRepository.pendingSyncCount();
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _inferenceService.dispose();
    super.dispose();
  }
}
