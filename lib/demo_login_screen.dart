import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'demo_welcome_screen.dart';
import 'demo_signup_screen.dart';
import 'ui/servo_theme.dart';

class DemoLoginScreen extends StatefulWidget {
  final String role;

  const DemoLoginScreen({super.key, required this.role});

  @override
  State<DemoLoginScreen> createState() => _DemoLoginScreenState();
}

class _DemoLoginScreenState extends State<DemoLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
  String? _error;

  static const Color primary = Color(0xFF1769E8);

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    final supabase = Supabase.instance.client;
    final email = _emailCtrl.text.trim().toLowerCase();
    User? authenticatedUser;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // End any previous session before signing into another account.
      if (supabase.auth.currentSession != null) {
        await supabase.auth.signOut();
      }

      final response = await supabase.auth.signInWithPassword(
        email: email,
        password: _passCtrl.text,
      );

      final user = response.user;
      authenticatedUser = user;

      if (user == null) {
        throw Exception('Login failed. Please try again.');
      }

      final profile =
          await supabase
              .from('profiles')
              .select('role, name, whatsapp')
              .eq('id', user.id)
              .maybeSingle();

      if (profile == null) {
        await supabase.auth.signOut();
        throw Exception('User profile not found.');
      }

      final actualRole = profile['role'] as String?;
      final expectedRole = switch (widget.role) {
        'technician' => 'professional',
        'admin' => 'admin',
        _ => 'customer',
      };

      // An Admin may arrive through a Customer/Technician login entry point.
      // Keep the authenticated database role intact and route by that role;
      // the Admin panel provides read-only previews for the other app shells.
      final adminUniversalLogin = actualRole == 'admin';
      if (actualRole != expectedRole && !adminUniversalLogin) {
        await supabase.auth.signOut();
        throw Exception('This account is not registered as ${widget.role}.');
      }

      if (!mounted) {
        await _clearFailedLogin(
          supabase,
          authenticatedUser,
          'Login screen was closed before authentication completed.',
        );
        return;
      }

      setState(() {
        _loading = false;
      });

      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthException catch (e) {
      final message = await _clearFailedLogin(
        supabase,
        authenticatedUser,
        e.message,
      );
      if (!mounted) return;

      setState(() {
        _error = message;
        _loading = false;
      });
    } catch (e) {
      final message = await _clearFailedLogin(
        supabase,
        authenticatedUser,
        e.toString().replaceFirst('Exception: ', ''),
      );
      if (!mounted) return;

      setState(() {
        _error = message;
        _loading = false;
      });
    }
  }

  Future<String> _clearFailedLogin(
    SupabaseClient supabase,
    User? user,
    String message,
  ) async {
    if (user == null || supabase.auth.currentUser?.id != user.id) {
      return message;
    }

    try {
      await supabase.auth.signOut();
      return message;
    } catch (error) {
      return '$message (Could not clear the signed-in session: $error)';
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCustomer = widget.role == 'customer';
    final roleLabel =
        widget.role == 'admin'
            ? 'Admin Login'
            : (isCustomer ? 'Customer Login' : 'Technician Login');

    return Scaffold(
      backgroundColor: ServoColors.background,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFEEF4FF), Color(0xFFE2ECFC)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    ServoHeroContainer(
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                      borderRadius: BorderRadius.circular(24),
                      child: Row(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.home_repair_service_rounded,
                              color: primary,
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ServO',
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Your Home, Our Priority.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    roleLabel,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    ServoCard(
                      padding: const EdgeInsets.all(26),
                      radius: 24,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Sign In',
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: ServoColors.navy,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'Enter your registered email and password',
                              style: TextStyle(
                                fontSize: 13,
                                color: ServoColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 22),
                            TextFormField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                prefixIcon: Icon(
                                  Icons.email_outlined,
                                  color: primary,
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Please enter your email';
                                }
                                if (!v.contains('@')) {
                                  return 'Enter a valid email address';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _passCtrl,
                              obscureText: _obscure,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(
                                  Icons.lock_outline,
                                  color: primary,
                                ),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: ServoColors.textMuted,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscure = !_obscure;
                                    });
                                  },
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Please enter your password';
                                }
                                if (v.length < 8) {
                                  return 'Password must be at least 8 characters';
                                }
                                return null;
                              },
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: ServoColors.dangerBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: ServoColors.danger.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      color: ServoColors.danger,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _error!,
                                        style: const TextStyle(
                                          color: ServoColors.danger,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: ElevatedButton(
                                onPressed: _loading ? null : _login,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child:
                                    _loading
                                        ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                        : Text(
                                          widget.role == 'admin'
                                              ? 'Login as Admin'
                                              : isCustomer
                                              ? 'Login as Customer'
                                              : 'Login as Technician',
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          "Don't have an account? ",
                          style: TextStyle(color: ServoColors.textSecondary),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (_) => DemoSignupScreen(role: widget.role),
                              ),
                            );
                          },
                          child: const Text(
                            'Sign Up',
                            style: TextStyle(
                              color: primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const DemoWelcomeScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                      label: const Text('Back to Welcome'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
