import 'package:flutter/material.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/auth/reset_password_screen.dart';
import 'presentation/screens/dashboard/dashboard_shell.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/state/app_state.dart';
import 'presentation/state/app_state_scope.dart';

class FitMeAiApp extends StatefulWidget {
  const FitMeAiApp({super.key, this.appStateOverride});

  final AppState? appStateOverride;

  @override
  State<FitMeAiApp> createState() => _FitMeAiAppState();
}

class _FitMeAiAppState extends State<FitMeAiApp> {
  late final AppState _appState;
  late final bool _ownsState;

  @override
  void initState() {
    super.initState();
    _ownsState = widget.appStateOverride == null;
    _appState = widget.appStateOverride ?? AppState();
    _appState.initialize();
  }

  @override
  void dispose() {
    if (_ownsState) {
      _appState.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      state: _appState,
      child: MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme(),
        home: ListenableBuilder(
          listenable: _appState,
          builder: (context, _) {
            if (!_appState.isInitialized) {
              return const SplashScreen();
            }
            if (_appState.pendingPasswordRecovery) {
              return const ResetPasswordScreen();
            }
            if (!_appState.isAuthenticated) {
              return const LoginScreen();
            }
            return const DashboardShell();
          },
        ),
      ),
    );
  }
}
