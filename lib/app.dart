import 'package:material_ui/material_ui.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/repositories_scope.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/signup_screen.dart';
import 'features/home/main_shell.dart';
import 'models/auth_session.dart';
import 'repositories/app_repositories.dart';

class BraketlyApp extends StatefulWidget {
  const BraketlyApp({super.key, required this.repositories});

  final AppRepositories repositories;

  @override
  State<BraketlyApp> createState() => _BraketlyAppState();
}

class _BraketlyAppState extends State<BraketlyApp> {
  AuthSession? _session;
  bool _isCheckingSession = true;
  bool _showSignup = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    AuthSession? session;
    try {
      session = await widget.repositories.auth.getCurrentSession();
    } catch (_) {
      session = null;
    }
    if (!mounted) return;
    setState(() {
      _session = session;
      _isCheckingSession = false;
    });
  }

  Widget _buildHome() {
    if (_isCheckingSession) return const _SplashView();

    final session = _session;
    if (session == null) {
      return _showSignup
          ? SignupScreen(
              onSignupSuccess: (s) => setState(() {
                _session = s;
                _showSignup = false;
              }),
              onBackToLogin: () => setState(() => _showSignup = false),
            )
          : LoginScreen(
              onLoginSuccess: (s) => setState(() => _session = s),
              onOpenSignup: () => setState(() => _showSignup = true),
            );
    }

    return MainShell(
      session: session,
      onSessionUpdated: (s) => setState(() => _session = s),
      onLogout: () => setState(() {
        _session = null;
        _showSignup = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RepositoriesScope(
      repositories: widget.repositories,
      child: MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: _buildHome(),
      ),
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppConfig.appName,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
            ),
            const SizedBox(height: 20),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
