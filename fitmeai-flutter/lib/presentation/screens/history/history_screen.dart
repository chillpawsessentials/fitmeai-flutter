import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../state/app_state_scope.dart';
import '../../widgets/fit_badges.dart';
import '../product/analysis_result_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final items = appState.history;

    return Scaffold(
      appBar: AppBar(title: const Text('Analysis History')),
      body: RefreshIndicator(
        onRefresh: appState.refreshAllUserData,
        child: items.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(32),
                children: [
                  const SizedBox(height: 60),
                  const Icon(
                    Icons.history_toggle_off_rounded,
                    size: 54,
                    color: AppTheme.accentRose,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No saved recommendations yet',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your analyzed dresses and tops will appear here so you can compare sizes anytime.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final dateStr = DateFormat.yMMMd().format(item.createdAt.toLocal());

                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.surfaceBlush,
                        child: Text(
                          item.recommendedSize ?? '—',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryPlum,
                          ),
                        ),
                      ),
                      title: Text(
                        item.productName ?? 'Analyzed Garment',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.brand ?? 'Brand'} • ${item.category?.label ?? 'Apparel'} • $dateStr',
                          ),
                          if (item.confidenceLevel != null) ...[
                            const SizedBox(height: 6),
                            StatusPill(
                              label: confidenceLabel(item.confidenceLevel!),
                              color: confidenceColor(item.confidenceLevel!),
                            ),
                          ],
                        ],
                      ),
                      trailing: IconButton(
                        tooltip: 'Delete entry',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => appState.deleteHistoryItem(item.id),
                      ),
                      onTap: () async {
                        final detail = await appState.loadHistoryDetail(item);
                        if (detail != null && context.mounted) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AnalysisResultScreen(
                                product: detail.product,
                                recommendation: detail.recommendation,
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  );
                },
              ),
      ),
    );
  }
}
