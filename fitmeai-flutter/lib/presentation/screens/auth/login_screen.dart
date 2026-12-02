import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../state/app_state_scope.dart';
import '../../widgets/brand_logo.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _supabaseUrlCtrl = TextEditingController();
  final _supabaseAnonKeyCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;
  bool _showBackendSetup = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _supabaseUrlCtrl.dispose();
    _supabaseAnonKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final appState = AppStateScope.read(context);
    if (!appState.isBackendConfigured) {
      setState(() => _showBackendSetup = true);
      _showSnack(
        'Connect your Supabase project URL and Anon Key first.',
        isError: true,
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      await appState.signIn(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
      );
    } catch (e) {
      if (mounted) {
        _showSnack(_friendlyAuthError(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleSaveBackendConfig() async {
    final url = _supabaseUrlCtrl.text.trim();
    final key = _supabaseAnonKeyCtrl.text.trim();
    if (!url.startsWith('https://') || key.isEmpty) {
      _showSnack(
        'Enter a valid https:// Supabase URL and Anon Key.',
        isError: true,
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await AppStateScope.read(context).configureBackend(url: url, anonKey: key);
      if (mounted) {
        setState(() => _showBackendSetup = false);
        _showSnack('Supabase backend connected! You can now sign in or create an account.');
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Failed to initialize Supabase: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _friendlyAuthError(Object e) {
    final raw = e.toString();
    if (raw.contains('Invalid login credentials')) {
      return 'Incorrect email or password.';
    }
    if (raw.contains('Email not confirmed')) {
      return 'Please verify your email address before signing in.';
    }
    return raw.replaceFirst('AuthException: ', '');
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.statusError : AppTheme.statusSuccess,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: BrandLogo(size: 52, showHeadline: true)),
                  const SizedBox(height: 28),
                  if (!appState.isBackendConfigured) ...[
                    _buildBackendRequiredBanner(),
                    const SizedBox(height: 16),
                  ],
                  if (_showBackendSetup && !appState.isBackendConfigured) ...[
                    _buildBackendSetupCard(),
                    const SizedBox(height: 18),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Welcome back',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Sign in to access your private body profile and dress/top fit history.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 20),
                            TextFormField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              validator: Validators.validateEmail,
                              decoration: const InputDecoration(
                                labelText: 'Email address',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              validator: (v) =>
                                  (v == null || v.isEmpty) ? 'Password is required.' : null,
                              onFieldSubmitted: (_) => _handleLogin(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const ForgotPasswordScreen(),
                                    ),
                                  );
                                },
                                child: const Text('Forgot password?'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            FilledButton(
                              onPressed: _submitting ? null : _handleLogin,
                              child: _submitting
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Sign In'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'New to FitMeAI?',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SignupScreen(),
                            ),
                          );
                        },
                        child: const Text(
                          'Create Account',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackendRequiredBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.statusWarning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.statusWarning.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.cloud_off_outlined, color: AppTheme.statusWarning, size: 18),
              SizedBox(width: 8),
              Text(
                'Supabase Backend Not Configured',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.statusWarning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'This build does not have SUPABASE_URL and SUPABASE_ANON_KEY embedded yet. Connect your Supabase project below or build with --dart-define-from-file=.env.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => setState(() => _showBackendSetup = !_showBackendSetup),
            icon: const Icon(Icons.settings_ethernet, size: 18),
            label: Text(_showBackendSetup ? 'Hide Setup' : 'Connect Supabase Project'),
          ),
        ],
      ),
    );
  }

  Widget _buildBackendSetupCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Connect Supabase Project',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _supabaseUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Supabase Project URL',
                hintText: 'https://your-project.supabase.co',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _supabaseAnonKeyCtrl,
              decoration: const InputDecoration(
                labelText: 'Supabase Anon Key (Public)',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _submitting ? null : _handleSaveBackendConfig,
              child: const Text('Save & Connect'),
            ),
          ],
        ),
      ),
    );
  }
}
