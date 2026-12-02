import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/supabase_gateway.dart';
import '../../state/app_state_scope.dart';
import '../auth/reset_password_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account & All Data?'),
        content: const Text(
          'This permanently deletes your FitMeAI account, front/side body photos, saved measurements, and analysis history. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.statusError),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    try {
      await AppStateScope.read(context).deleteAccountAndData();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: AppTheme.statusError,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final user = appState.currentUser;
    final profile = appState.profile;

    return Scaffold(
      appBar: AppBar(title: const Text('Account Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const CircleAvatar(
                radius: 24,
                backgroundColor: AppTheme.surfaceBlush,
                child: Icon(Icons.person_outline, color: AppTheme.primaryPlum),
              ),
              title: Text(
                (profile?.fullName?.isNotEmpty ?? false)
                    ? profile!.fullName!
                    : 'FitMeAI Member',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(user?.email ?? ''),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.straighten),
                  title: const Text('Measurement Units'),
                  subtitle: Text(
                    appState.useUsUnits
                        ? 'US Customary (ft/in, lbs)'
                        : 'Metric (cm, kg)',
                  ),
                  trailing: Switch(
                    value: appState.useUsUnits,
                    onChanged: (us) =>
                        appState.setPreferredUnits(us ? 'us' : 'metric'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cloud_done_outlined),
                  title: const Text('Backend Connection'),
                  subtitle: Text(
                    SupabaseGateway.activeUrl.isNotEmpty
                        ? SupabaseGateway.activeUrl
                        : 'Connected',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_reset_outlined),
                  title: const Text('Change Password'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const ResetPasswordScreen(isFromSettings: true),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: appState.isBusy ? null : appState.signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Log Out'),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppTheme.statusError),
            onPressed:
                appState.isBusy ? null : () => _confirmDeleteAccount(context),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete Account & All Personal Data'),
          ),
        ],
      ),
    );
  }
}
