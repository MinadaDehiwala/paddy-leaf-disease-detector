import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';

class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Paddy Leaf Disease Scan'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Center(
                  child: Text(
                    state.canUseCloudHistory ? 'Cloud: ON' : 'Cloud: OFF',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Center(
                  child: Text(
                    state.isAnonymous
                        ? 'Guest'
                        : (state.userEmail ?? 'Signed in'),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Text(
                    state.isModelLoaded
                        ? 'Model: ${state.currentModelVersion}'
                        : 'Model: loading',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Logout',
                onPressed: state.signOut,
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (state.isAnonymous) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber),
                  ),
                  child: const Text(
                    'Guest mode active. Cloud history is disabled until you log in.',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (state.isInitializing) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 16),
                const Text('Initializing Firebase and model runtime...'),
              ],
              _ImageCard(file: state.selectedImage),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: state.isPredicting
                          ? null
                          : state.pickFromCamera,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Camera'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: state.isPredicting
                          ? null
                          : state.pickFromGallery,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Gallery'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: state.isPredicting
                    ? null
                    : state.classifySelectedImage,
                icon: state.isPredicting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.biotech_outlined),
                label: const Text('Detect Disease'),
              ),
              if (state.error != null) ...[
                const SizedBox(height: 12),
                Text(state.error!, style: const TextStyle(color: Colors.red)),
              ],
              if (!state.isModelLoaded &&
                  state.initializationError != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Model init issue detected. You can retry initialization.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: state.isInitializing
                      ? null
                      : state.retryInitialization,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry Initialization'),
                ),
              ],
              if (state.pendingSyncItems > 0) ...[
                const SizedBox(height: 12),
                Text(
                  'Pending cloud sync: ${state.pendingSyncItems}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (state.latestPrediction != null) ...[
                const SizedBox(height: 20),
                _ResultCard(),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ImageCard extends StatelessWidget {
  const _ImageCard({required this.file});

  final File? file;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 260,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black12),
      ),
      child: file == null
          ? const Center(child: Text('Select or capture a paddy leaf image'))
          : ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                file!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
                  child: Text('Could not load image. Please pick again.'),
                ),
              ),
            ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final prediction = state.latestPrediction!;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Prediction: ${prediction.predictedClass}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Confidence: ${(prediction.confidence * 100).toStringAsFixed(2)}%',
            ),
            const SizedBox(height: 12),
            Text(
              'Top candidates',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            ...prediction.topK.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(item.label)),
                    Text('${(item.score * 100).toStringAsFixed(2)}%'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
