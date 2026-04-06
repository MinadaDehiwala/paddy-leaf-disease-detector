import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_core/firebase_core.dart';

import 'core/app_state.dart';
import 'data/repositories/firebase_history_remote_repository.dart';
import 'data/repositories/firebase_model_manifest_repository.dart';
import 'data/repositories/local_history_repository.dart';
import 'data/repositories/local_model_manifest_repository.dart';
import 'data/repositories/offline_first_history_repository.dart';
import 'data/services/auth_service.dart';
import 'data/services/inference_service.dart';
import 'data/services/model_update_service.dart';
import 'features/auth/auth_gate.dart';
import 'features/history/history_screen.dart';
import 'features/scan/scan_screen.dart';
import 'firebase_options.dart';

class PaddyDiseaseApp extends StatelessWidget {
  const PaddyDiseaseApp({super.key});

  Future<_BootstrapDeps> _bootstrapDeps() async {
    var firebaseReady = false;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      firebaseReady = true;
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    } catch (_) {
      firebaseReady = false;
    }

    final authService = firebaseReady ? AuthService() : AuthService.offline();
    final localHistoryRepository = LocalHistoryRepository();
    final remoteHistoryRepository = firebaseReady
        ? FirebaseHistoryRemoteRepository()
        : null;
    final historyRepository = OfflineFirstHistoryRepository(
      localRepository: localHistoryRepository,
      remoteRepository: remoteHistoryRepository,
    );

    final manifestRepository = firebaseReady
        ? FirebaseModelManifestRepository()
        : LocalModelManifestRepository();

    final inferenceService = InferenceService();
    final modelUpdateService = ModelUpdateService(
      manifestRepository: manifestRepository,
      storage: firebaseReady ? FirebaseStorage.instance : null,
    );

    return _BootstrapDeps(
      authService: authService,
      historyRepository: historyRepository,
      inferenceService: inferenceService,
      modelUpdateService: modelUpdateService,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_BootstrapDeps>(
      future: _bootstrapDeps(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: Text('Failed to initialize app: ${snapshot.error}'),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const MaterialApp(home: _BootstrapScreen());
        }
        final deps = snapshot.data!;

        return ChangeNotifierProvider(
          create: (_) => AppState(
            authService: deps.authService,
            historyRepository: deps.historyRepository,
            modelUpdateService: deps.modelUpdateService,
            inferenceService: deps.inferenceService,
          )..initialize(),
          child: MaterialApp(
            title: 'Paddy Disease Detector',
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF1B7F45),
              ),
              useMaterial3: true,
            ),
            home: const AuthGate(),
          ),
        );
      },
    );
  }
}

class _BootstrapDeps {
  _BootstrapDeps({
    required this.authService,
    required this.historyRepository,
    required this.inferenceService,
    required this.modelUpdateService,
  });

  final AuthService authService;
  final OfflineFirstHistoryRepository historyRepository;
  final InferenceService inferenceService;
  final ModelUpdateService modelUpdateService;
}

class _BootstrapScreen extends StatelessWidget {
  const _BootstrapScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class MainTabs extends StatefulWidget {
  const MainTabs({super.key});

  @override
  State<MainTabs> createState() => _MainTabsState();
}

class _MainTabsState extends State<MainTabs> {
  int _index = 0;

  static const _screens = [ScanScreen(), HistoryScreen()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.document_scanner_outlined),
            label: 'Scan',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
        ],
      ),
    );
  }
}
