import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../domain/entities/prediction.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          state.pendingSyncItems > 0
              ? 'Prediction History (${state.pendingSyncItems} pending)'
              : 'Prediction History',
        ),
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
          IconButton(
            tooltip: 'Sync pending',
            onPressed: state.canUseCloudHistory ? state.syncNow : null,
            icon: const Icon(Icons.sync),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: state.signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!state.canUseCloudHistory)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber),
              ),
              child: const Text(
                'Cloud history requires login. You can still view local offline history.',
              ),
            ),
          Expanded(
            child: StreamBuilder<List<Prediction>>(
              stream: state.historyStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final items = snapshot.data ?? const [];
                if (items.isEmpty) {
                  return const Center(
                    child: Text('No prediction history yet.'),
                  );
                }

                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      title: Text(item.predictedClass),
                      subtitle: Text(
                        '${DateFormat.yMMMd().add_jm().format(item.timestamp.toLocal())} • ${(item.confidence * 100).toStringAsFixed(1)}%',
                      ),
                      trailing: Text(item.modelVersion),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
