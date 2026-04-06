import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/hash_utils.dart';
import '../../core/utils/model_manifest_utils.dart';
import '../../domain/repositories/model_manifest_repository.dart';

class ModelRuntimeFiles {
  ModelRuntimeFiles({
    required this.version,
    required this.modelFile,
    required this.labelsFile,
    required this.inputSize,
  });

  final String version;
  final File modelFile;
  final File labelsFile;
  final int inputSize;
}

class ModelUpdateService {
  ModelUpdateService({
    required ModelManifestRepository manifestRepository,
    FirebaseStorage? storage,
  }) : _manifestRepository = manifestRepository,
       _storage = storage;

  static const _prefVersionKey = 'model_version';
  static const _prefInputSizeKey = 'model_input_size';

  final ModelManifestRepository _manifestRepository;
  final FirebaseStorage? _storage;

  bool _isUsableFile(File file) => file.existsSync() && file.lengthSync() > 0;

  Future<(Directory, File, File)> _ensureBundledRuntimeFiles() async {
    final dir = await getApplicationSupportDirectory();
    final modelsDir = Directory(p.join(dir.path, 'models'));
    if (!modelsDir.existsSync()) {
      modelsDir.createSync(recursive: true);
    }

    final bundledModel = File(p.join(modelsDir.path, 'bundled_model.tflite'));
    final bundledLabels = File(p.join(modelsDir.path, 'bundled_labels.txt'));

    if (!_isUsableFile(bundledModel)) {
      final data = await rootBundle.load('assets/models/model.tflite');
      await bundledModel.writeAsBytes(data.buffer.asUint8List(), flush: true);
    }
    if (!_isUsableFile(bundledLabels)) {
      final text = await rootBundle.loadString('assets/models/labels.txt');
      await bundledLabels.writeAsString(text, flush: true);
    }

    return (modelsDir, bundledModel, bundledLabels);
  }

  Future<ModelRuntimeFiles> prepareBundledFallback({
    bool clearCachedVersion = false,
  }) async {
    final (modelsDir, bundledModel, bundledLabels) =
        await _ensureBundledRuntimeFiles();

    if (clearCachedVersion) {
      final prefs = await SharedPreferences.getInstance();
      final localVersion = prefs.getString(_prefVersionKey);
      if (localVersion != null && localVersion != 'bundled') {
        final localModel = File(
          p.join(modelsDir.path, '$localVersion.model.tflite'),
        );
        final localLabels = File(
          p.join(modelsDir.path, '$localVersion.labels.txt'),
        );
        if (localModel.existsSync()) {
          await localModel.delete();
        }
        if (localLabels.existsSync()) {
          await localLabels.delete();
        }
      }
      await prefs.remove(_prefVersionKey);
      await prefs.remove(_prefInputSizeKey);
    }

    return ModelRuntimeFiles(
      version: 'bundled',
      modelFile: bundledModel,
      labelsFile: bundledLabels,
      inputSize: 224,
    );
  }

  Future<ModelRuntimeFiles> prepareModel() async {
    final (modelsDir, bundledModel, bundledLabels) =
        await _ensureBundledRuntimeFiles();

    var active = ModelRuntimeFiles(
      version: 'bundled',
      modelFile: bundledModel,
      labelsFile: bundledLabels,
      inputSize: 224,
    );

    final prefs = await SharedPreferences.getInstance();
    final localVersion = prefs.getString(_prefVersionKey);
    final localInputSize = prefs.getInt(_prefInputSizeKey) ?? 224;

    if (localVersion != null) {
      final localModel = File(
        p.join(modelsDir.path, '$localVersion.model.tflite'),
      );
      final localLabels = File(
        p.join(modelsDir.path, '$localVersion.labels.txt'),
      );
      if (_isUsableFile(localModel) && _isUsableFile(localLabels)) {
        active = ModelRuntimeFiles(
          version: localVersion,
          modelFile: localModel,
          labelsFile: localLabels,
          inputSize: localInputSize,
        );
      }
    }

    try {
      final manifest = await _manifestRepository.fetchLatestManifest();
      if (manifest == null || manifest.version == active.version) {
        return active;
      }
      if (!isManifestUsable(manifest)) {
        return active;
      }
      final storage = _storage;
      if (storage == null) {
        return active;
      }

      final candidateModel = File(
        p.join(modelsDir.path, '${manifest.version}.model.tflite'),
      );
      final candidateLabels = File(
        p.join(modelsDir.path, '${manifest.version}.labels.txt'),
      );

      await storage.ref(manifest.modelPath).writeToFile(candidateModel);
      await storage.ref(manifest.labelsPath).writeToFile(candidateLabels);

      if (!_isUsableFile(candidateModel) || !_isUsableFile(candidateLabels)) {
        if (candidateModel.existsSync()) {
          await candidateModel.delete();
        }
        if (candidateLabels.existsSync()) {
          await candidateLabels.delete();
        }
        return active;
      }

      final modelHash = await sha256OfFile(candidateModel);
      final labelsHash = await sha256OfFile(candidateLabels);

      if (!checksumPairMatches(
        modelActual: modelHash,
        modelExpected: manifest.modelSha256,
        labelsActual: labelsHash,
        labelsExpected: manifest.labelsSha256,
      )) {
        if (candidateModel.existsSync()) {
          await candidateModel.delete();
        }
        if (candidateLabels.existsSync()) {
          await candidateLabels.delete();
        }
        return active;
      }

      await prefs.setString(_prefVersionKey, manifest.version);
      await prefs.setInt(_prefInputSizeKey, manifest.inputSize);

      return ModelRuntimeFiles(
        version: manifest.version,
        modelFile: candidateModel,
        labelsFile: candidateLabels,
        inputSize: manifest.inputSize,
      );
    } catch (_) {
      // Any manifest/network/storage failure keeps the app on the last-known-good model.
      return active;
    }
  }
}
