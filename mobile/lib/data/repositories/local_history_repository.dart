import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/prediction.dart';

class LocalHistoryRepository {
  LocalHistoryRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const _cacheKey = 'prediction_history_cache_v1';
  static const _pendingKey = 'prediction_history_pending_v1';

  final SharedPreferences? _prefs;
  SharedPreferences? _resolvedPrefs;

  final StreamController<List<Prediction>> _controller =
      StreamController<List<Prediction>>.broadcast();
  final List<Prediction> _items = <Prediction>[];
  final List<Prediction> _pending = <Prediction>[];

  Future<void> initialize() async {
    _resolvedPrefs ??= _prefs ?? await SharedPreferences.getInstance();
    _items
      ..clear()
      ..addAll(await _readList(_cacheKey));
    _pending
      ..clear()
      ..addAll(await _readList(_pendingKey));
    _emit();
  }

  Stream<List<Prediction>> streamPredictions() async* {
    yield List<Prediction>.unmodifiable(_items);
    yield* _controller.stream;
  }

  Future<void> saveLocalPrediction(Prediction prediction) async {
    _items.insert(0, prediction);
    await _writeList(_cacheKey, _items);
    _emit();
  }

  Future<void> mergeRemotePredictions(
    List<Prediction> remotePredictions,
  ) async {
    if (remotePredictions.isEmpty) {
      return;
    }

    final merged = <String, Prediction>{};
    for (final item in [..._items, ...remotePredictions]) {
      merged[_predictionKey(item)] = item;
    }

    final sorted = merged.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _items
      ..clear()
      ..addAll(sorted);
    await _writeList(_cacheKey, _items);
    _emit();
  }

  Future<void> addPendingPrediction(Prediction prediction) async {
    _pending.add(prediction);
    await _writeList(_pendingKey, _pending);
  }

  List<Prediction> pendingPredictions() => List<Prediction>.from(_pending);

  Future<void> removeSyncedPredictions(List<Prediction> synced) async {
    if (synced.isEmpty) {
      return;
    }
    final syncedKeys = synced.map(_predictionKey).toSet();
    _pending.removeWhere((item) => syncedKeys.contains(_predictionKey(item)));
    await _writeList(_pendingKey, _pending);
  }

  int pendingCount() => _pending.length;

  Future<void> _writeList(String key, List<Prediction> values) async {
    _resolvedPrefs ??= _prefs ?? await SharedPreferences.getInstance();
    final encoded = values.map(_predictionToJson).toList(growable: false);
    await _resolvedPrefs!.setString(key, jsonEncode(encoded));
  }

  Future<List<Prediction>> _readList(String key) async {
    _resolvedPrefs ??= _prefs ?? await SharedPreferences.getInstance();
    final raw = _resolvedPrefs!.getString(key);
    if (raw == null || raw.isEmpty) {
      return <Prediction>[];
    }

    try {
      final parsed = jsonDecode(raw) as List<dynamic>;
      return parsed
          .map(
            (item) =>
                Prediction.fromMap(Map<String, dynamic>.from(item as Map)),
          )
          .toList(growable: false);
    } catch (_) {
      return <Prediction>[];
    }
  }

  void _emit() {
    _controller.add(List<Prediction>.unmodifiable(_items));
  }

  static Map<String, dynamic> _predictionToJson(Prediction prediction) {
    return <String, dynamic>{
      'predictedClass': prediction.predictedClass,
      'confidence': prediction.confidence,
      'topK': prediction.topK
          .map((item) => item.toMap())
          .toList(growable: false),
      'modelVersion': prediction.modelVersion,
      'timestamp': prediction.timestamp.toUtc().toIso8601String(),
      'deviceInfo': prediction.deviceInfo,
    };
  }

  static String _predictionKey(Prediction prediction) {
    return '${prediction.timestamp.toUtc().toIso8601String()}|'
        '${prediction.predictedClass}|'
        '${prediction.confidence.toStringAsFixed(6)}|'
        '${prediction.modelVersion}';
  }
}
