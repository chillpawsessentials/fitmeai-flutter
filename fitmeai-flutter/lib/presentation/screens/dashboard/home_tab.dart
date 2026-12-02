import 'package:flutter/material.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../state/app_state_scope.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/fit_badges.dart';
import '../product/analysis_result_screen.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.onGoToAnalyze,
    required this.onGoToBodyProfile,
    required this.onGoToHistory,
  });

  final VoidCallback onGoToAnalyze;
  final VoidCallback onGoToBodyProfile;
  final VoidCallback onGoToHistory;

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final profile = appState.profile;
    final body = appState.activeMeasurement;
    final useUs = appState.useUsUnits;
    final firstName = (profile?.fullName ?? '').trim().split(' ').first;
    final greeting = firstName.isNotEmpty ? 'Welcome back, $firstName' : 'Welcome to FitMeAI';

    final hasPhotos = appState.frontPhoto != null && appState.sidePhoto != null;
    final hasMeasurements = body?.hasCoreMeasurements ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const BrandLogo(size: 32),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: appState.isBusy ? null : appState.refreshAllUserData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: appState.refreshAllUserData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            // Hero welcome banner
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.primaryPlum, Color(0xFF472531)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    greeting,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    AppConfig.headline,
                    style: TextStyle(
                      color: Color(0xFFF3DFD9),
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.accentRose,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onGoToAnalyze,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Analyze a Dress or Top URL'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Saved Body Profile summary card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Your Body Profile',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        TextButton(
                          onPressed: onGoToBodyProfile,
                          child: const Text('Manage Profile'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        StatusPill(
                          label: hasPhotos ? 'Front & Side Photos Saved' : 'Photos Needed',
                          color: hasPhotos
                              ? AppTheme.statusSuccess
                              : AppTheme.statusWarning,
                          icon: hasPhotos ? Icons.check_circle : Icons.camera_alt_outlined,
                        ),
                        StatusPill(
                          label: hasMeasurements
                              ? 'Measurements Ready'
                              : 'Measurements Needed',
                          color: hasMeasurements
                              ? AppTheme.statusSuccess
                              : AppTheme.statusWarning,
                          icon: hasMeasurements ? Icons.straighten : Icons.edit_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _MetricTile(
                          label: 'Height',
                          value: profile?.heightCm != null
                              ? UnitConverter.formatHeight(
                                  profile!.heightCm!,
                                  useUsUnits: useUs,
                                )
                              : 'Not set',
                        ),
                        _MetricTile(
                          label: 'Bust',
                          value: body?.bustCm != null
                              ? UnitConverter.formatLength(
                                  body!.bustCm!,
                                  useUsUnits: useUs,
                                )
                              : '—',
                        ),
                        _MetricTile(
                          label: 'Waist',
                          value: body?.waistCm != null
                              ? UnitConverter.formatLength(
                                  body!.waistCm!,
                                  useUsUnits: useUs,
                                )
                              : '—',
                        ),
                        _MetricTile(
                          label: 'Hips',
                          value: body?.hipsCm != null
                              ? UnitConverter.formatLength(
                                  body!.hipsCm!,
                                  useUsUnits: useUs,
                                )
                              : '—',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Recent Recommendations
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Fit Analyses',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (appState.history.isNotEmpty)
                  TextButton(
                    onPressed: onGoToHistory,
                    child: const Text('View All'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (appState.history.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.checkroom_outlined,
                        size: 38,
                        color: AppTheme.accentRose,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No product analyses yet',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Complete your body profile and paste any women\'s dress or top URL to see your best fit.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              )
            else
              ...appState.history.take(3).map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.surfaceBlush,
                        child: Text(
                          item.recommendedSize ?? '?',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryPlum,
                          ),
                        ),
                      ),
                      title: Text(
                        item.productName ?? 'Analyzed Product',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${item.brand ?? 'Brand'} • ${item.category?.label ?? 'Apparel'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: item.confidenceLevel != null
                          ? StatusPill(
                              label: item.confidenceLevel!.toUpperCase(),
                              color: confidenceColor(item.confidenceLevel!),
                            )
                          : const Icon(Icons.chevron_right),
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
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: AppTheme.bgIvory,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
