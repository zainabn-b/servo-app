import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'demo_login_screen.dart';
import 'ui/servo_theme.dart';

class DemoSignupScreen extends StatefulWidget {
  final String role;

  const DemoSignupScreen({super.key, required this.role});

  @override
  State<DemoSignupScreen> createState() => _DemoSignupScreenState();
}

class _DemoSignupScreenState extends State<DemoSignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _experienceCtrl = TextEditingController();
  final _skillsCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  String _selectedRole = 'Customer';
  bool _obscure = true;
  bool _loading = false;

  static const Color primary = Color(0xFF1769E8);

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.role == 'technician' ? 'Technician' : 'Customer';
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      final role = _selectedRole == 'Technician' ? 'professional' : 'customer';

      final response = await Supabase.instance.client.auth.signUp(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
        data: {
          'name': _nameCtrl.text.trim(),
          'role': role,
          'whatsapp': _phoneCtrl.text.trim(),
          'city': _cityCtrl.text.trim(),
          'area': _areaCtrl.text.trim(),
          if (role == 'customer') 'date_of_birth': _dobCtrl.text.trim(),
          if (role == 'professional') ...{
            'experience_years': _experienceCtrl.text.trim(),
            'skills':
                _skillsCtrl.text
                    .split(',')
                    .map((skill) => skill.trim())
                    .where((skill) => skill.isNotEmpty)
                    .toList(),
          },
        },
      );

      if (!mounted) return;

      setState(() => _loading = false);

      final needsEmailVerification = response.session == null;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder:
            (dialogContext) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 28),
                  SizedBox(width: 8),
                  Expanded(child: Text('Registration Successful!')),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Welcome, ${_nameCtrl.text}!'),
                  const SizedBox(height: 8),
                  Text('Role: $_selectedRole'),
                  const SizedBox(height: 8),
                  Text(
                    needsEmailVerification
                        ? 'Please verify your email before logging in. Technician profiles stay hidden until Admin approval.'
                        : role == 'professional'
                        ? 'Your technician profile is pending Admin review and will not accept bookings until approved.'
                        : 'Your account has been created successfully.',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primary),
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => DemoLoginScreen(
                              role:
                                  _selectedRole == 'Technician'
                                      ? 'technician'
                                      : 'customer',
                            ),
                      ),
                    );
                  },
                  child: const Text(
                    'Go to Login',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
      );
    } on AuthException catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _dobCtrl.dispose();
    _cityCtrl.dispose();
    _areaCtrl.dispose();
    _experienceCtrl.dispose();
    _skillsCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Create Account'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: ServoColors.border),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  ServoHeroContainer(
                    padding: const EdgeInsets.all(20),
                    borderRadius: BorderRadius.circular(22),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.person_add_alt_1_rounded,
                            color: primary,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Join ServO',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Create your verified home services account',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ServoCard(
                    padding: const EdgeInsets.all(24),
                    radius: 24,
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [

                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(
                            Icons.person_outline,
                            color: primary,
                          ),
                        ),
                        validator:
                            (v) =>
                                v == null || v.trim().isEmpty
                                    ? 'Enter your name'
                                    : null,
                      ),

                      const SizedBox(height: 14),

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
                            return 'Enter email';
                          }
                          if (!v.contains('@')) {
                            return 'Enter valid email';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 14),

                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(
                            Icons.phone_outlined,
                            color: primary,
                          ),
                        ),
                        validator:
                            (v) =>
                                v == null || v.trim().isEmpty
                                    ? 'Enter phone'
                                    : null,
                      ),

                      if (_selectedRole == 'Customer') ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _dobCtrl,
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Date of Birth',
                            prefixIcon: Icon(
                              Icons.cake_outlined,
                              color: primary,
                            ),
                          ),
                          onTap: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime(
                                now.year - 18,
                                now.month,
                                now.day,
                              ),
                              firstDate: DateTime(1900),
                              lastDate: now,
                            );
                            if (picked != null) {
                              _dobCtrl.text =
                                  '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                            }
                          },
                          validator:
                              (value) =>
                                  _selectedRole == 'Customer' &&
                                          (value?.isEmpty ?? true)
                                      ? 'Select your date of birth'
                                      : null,
                        ),
                      ],

                      const SizedBox(height: 14),

                      DropdownButtonFormField<String>(
                        initialValue: _selectedRole,
                        decoration: const InputDecoration(
                          labelText: 'Register As',
                          prefixIcon: Icon(
                            Icons.work_outline,
                            color: primary,
                          ),
                        ),
                        items:
                            ['Customer', 'Technician']
                                .map(
                                  (r) => DropdownMenuItem(
                                    value: r,
                                    child: Text(r),
                                  ),
                                )
                                .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _selectedRole = v);
                          }
                        },
                      ),

                      const SizedBox(height: 14),

                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _cityCtrl,
                              decoration: const InputDecoration(
                                labelText: 'City',
                                prefixIcon: Icon(
                                  Icons.location_city_outlined,
                                  color: primary,
                                ),
                              ),
                              validator:
                                  (value) =>
                                      value?.trim().isEmpty ?? true
                                          ? 'Enter your city'
                                          : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _areaCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Area',
                                prefixIcon: Icon(
                                  Icons.location_on_outlined,
                                  color: primary,
                                ),
                              ),
                              validator:
                                  (value) =>
                                      value?.trim().isEmpty ?? true
                                          ? 'Enter your area'
                                          : null,
                            ),
                          ),
                        ],
                      ),

                      if (_selectedRole == 'Technician') ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _experienceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Years of experience',
                            prefixIcon: Icon(
                              Icons.workspace_premium_outlined,
                              color: primary,
                            ),
                          ),
                          validator: (value) {
                            if (_selectedRole != 'Technician') return null;
                            final years = int.tryParse(value?.trim() ?? '');
                            return years == null || years < 0 || years > 60
                                ? 'Enter a value from 0 to 60'
                                : null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _skillsCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Skills (comma separated)',
                            hintText: 'AC service, gas refill, diagnostics',
                            prefixIcon: Icon(
                              Icons.handyman_outlined,
                              color: primary,
                            ),
                          ),
                          validator:
                              (value) =>
                                  _selectedRole == 'Technician' &&
                                          (value?.trim().isEmpty ?? true)
                                      ? 'Enter at least one skill'
                                      : null,
                        ),
                      ],

                      const SizedBox(height: 14),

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
                              setState(() => _obscure = !_obscure);
                            },
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Enter password';
                          }
                          if (v.length < 8) {
                            return 'Min 8 characters';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 14),

                      TextFormField(
                        controller: _confirmPassCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Confirm Password',
                          prefixIcon: Icon(
                            Icons.lock_outline,
                            color: primary,
                          ),
                        ),
                        validator: (v) {
                          if (v != _passCtrl.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _signup,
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
                                  : const Text(
                                    'Create Account',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      const Center(
                        child: Text(
                          'Create your real ServO account',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: ServoColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
