import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_panel.dart';
import 'customer/customer_nav_page.dart';
import 'demo_splash_screen.dart';
import 'demo_welcome_screen.dart';
import 'technician/technician_nav_page.dart';
import 'ui/servo_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) {
    throw StateError(
      'ServO configuration is missing. Supply SUPABASE_URL and '
      'SUPABASE_PUBLISHABLE_KEY with --dart-define.',
    );
  }

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  runApp(const ServOApp());
}

class ServOApp extends StatelessWidget {
  const ServOApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ServO',
      debugShowCheckedModeBanner: false,
      theme: ServoTheme.buildTheme(),
      home: const _AuthStartupRouter(),
    );
  }
}

class _AuthStartupRouter extends StatefulWidget {
  const _AuthStartupRouter();

  @override
  State<_AuthStartupRouter> createState() => _AuthStartupRouterState();
}

class _AuthStartupRouterState extends State<_AuthStartupRouter> {
  late final SupabaseClient _client;
  StreamSubscription<AuthState>? _authSubscription;
  Session? _session;
  Map<String, dynamic>? _profile;
  String? _error;
  String? _requestedUserId;
  int _requestId = 0;
  bool _hasHandledSession = false;
  bool _hasHadSession = false;
  bool _showWelcome = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _client = Supabase.instance.client;
    _authSubscription = _client.auth.onAuthStateChange.listen(
      (state) => _handleSession(state.session),
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _error = 'Could not restore your sign-in session: $error';
          _loading = false;
        });
      },
    );
    _handleSession(_client.auth.currentSession);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _handleSession(Session? session, {bool retry = false}) {
    final userId = session?.user.id;
    if (!retry && _hasHandledSession && userId == _requestedUserId) return;

    _hasHandledSession = true;
    _requestedUserId = userId;
    if (session != null) {
      _hasHadSession = true;
      _showWelcome = false;
    } else if (_hasHadSession) {
      _showWelcome = true;
    }
    final requestId = ++_requestId;
    setState(() {
      _session = session;
      _profile = null;
      _error = null;
      _loading = session != null;
    });

    if (session != null) {
      _loadProfile(session, requestId);
    }
  }

  Future<void> _loadProfile(Session session, int requestId) async {
    try {
      final profile =
          await _client
              .from('profiles')
              .select('role, name, whatsapp')
              .eq('id', session.user.id)
              .maybeSingle();

      if (!mounted || requestId != _requestId) return;
      if (profile == null) {
        throw StateError('Your account profile could not be found.');
      }

      final role = profile['role'] as String?;
      if (!{'customer', 'professional', 'admin'}.contains(role)) {
        throw StateError('Your account has an unsupported role.');
      }

      setState(() {
        _profile = profile;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = 'Could not load your account profile: $error';
        _loading = false;
      });
    }
  }

  Future<void> _signOutAfterError() async {
    try {
      await _client.auth.signOut();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not sign out: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: ServoColors.background,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ServoBrandMark(size: 64, radius: 20),
              const SizedBox(height: 20),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: ServoColors.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final session = _session;
    final profile = _profile;
    if (session == null) {
      if (_error != null) {
        return _StartupErrorPage(
          error: _error!,
          onRetry:
              () => _handleSession(_client.auth.currentSession, retry: true),
          onSignOut: _signOutAfterError,
        );
      }
      if (_showWelcome) return const DemoWelcomeScreen();
      return DemoSplashScreen(
        onComplete: () {
          if (mounted) setState(() => _showWelcome = true);
        },
      );
    }

    if (_error != null || profile == null) {
      return _StartupErrorPage(
        error: _error ?? 'Your account profile could not be loaded.',
        onRetry: () => _handleSession(session, retry: true),
        onSignOut: _signOutAfterError,
      );
    }

    final user = session.user;
    final name = (profile['name'] as String?)?.trim();
    final userName = name?.isNotEmpty == true ? name! : 'ServO User';
    final profilePhone = (profile['whatsapp'] as String?)?.trim();
    final metadataPhone = user.userMetadata?['whatsapp'] as String?;
    final phone =
        profilePhone?.isNotEmpty == true
            ? profilePhone!
            : metadataPhone?.trim() ?? '';

    return switch (profile['role']) {
      'admin' => AdminPanelShell(userId: user.id),
      'customer' => CustomerNavPage(
        userName: userName,
        userId: user.id,
        userEmail: user.email ?? '',
        userPhone: phone,
      ),
      'professional' => TechnicianNavPage(
        technicianName: userName,
        phone: phone,
        professionalId: user.id,
      ),
      _ => const DemoSplashScreen(),
    };
  }
}

class _StartupErrorPage extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  const _StartupErrorPage({
    required this.error,
    required this.onRetry,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ServoCard(
              padding: const EdgeInsets.all(28),
              radius: 24,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: ServoColors.dangerBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.cloud_off_rounded,
                      color: ServoColors.danger,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Could not restore your account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ServoColors.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: ServoColors.textSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: onSignOut,
                        child: const Text('Sign out'),
                      ),
                      ElevatedButton(
                        onPressed: onRetry,
                        child: const Text('Retry'),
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
}
