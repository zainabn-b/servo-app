import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../demo_login_screen.dart';
import '../customer/customer_reviews.dart';
import '../ui/servo_theme.dart';
import 'technician_repository.dart';

class TechnicianProfilePage extends StatefulWidget {
  final String name;
  final String phone;
  final String professionalId;

  const TechnicianProfilePage({
    super.key,
    required this.name,
    required this.phone,
    required this.professionalId,
  });

  @override
  State<TechnicianProfilePage> createState() => TechnicianProfilePageState();
}

class TechnicianProfilePageState extends State<TechnicianProfilePage> {
  static const Color primary = Color(0xFF1769E8);
  static const Color dark = Color(0xFF142B55);
  final _repository = TechnicianRepository();
  bool _isAvailable = true;
  TechnicianProfileData? _profile;
  bool _loading = true;
  String? _error;
  int _reviewsRevision = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _repository.fetchProfile(widget.professionalId);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _isAvailable = profile.availabilityStatus == 'available';
        _reviewsRevision++;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> reload() => _loadProfile();

  Future<void> _setAvailability(bool available) async {
    final oldValue = _isAvailable;
    setState(() => _isAvailable = available);
    try {
      await _repository.setAvailability(available);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isAvailable = oldValue);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update availability: $error')),
      );
    }
  }

  Future<void> _resubmitApplication() async {
    try {
      await _repository.resubmitApplication();
      await _loadProfile();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Application sent to Admin for review.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not resubmit application: $error')),
      );
    }
  }

  Future<void> _setPassword() async {
    final password = TextEditingController();
    final confirm = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Set your account password'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New password'),
                ),
                TextField(
                  controller: confirm,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save password'),
              ),
            ],
          ),
    );
    if (accepted != true) {
      password.dispose();
      confirm.dispose();
      return;
    }
    if (!mounted) {
      password.dispose();
      confirm.dispose();
      return;
    }
    final value = password.text;
    final same = value == confirm.text;
    password.dispose();
    confirm.dispose();
    if (value.length < 8 || !same) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !same ? 'Passwords do not match.' : 'Use at least 8 characters.',
          ),
        ),
      );
      return;
    }
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: value),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated securely.')),
        );
      }
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update password: ${error.message}'),
          ),
        );
      }
    }
  }

  Future<void> _logout() async {
    try {
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logout failed: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FF),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Could not load profile: $_error',
                        textAlign: TextAlign.center,
                      ),
                      TextButton.icon(
                        onPressed: _loadProfile,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
              : _buildProfile(_profile!),
    );
  }

  Widget _buildProfile(TechnicianProfileData profile) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 230,
          backgroundColor: primary,
          automaticallyImplyLeading: false,
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              decoration: const BoxDecoration(
                gradient: ServoColors.heroGradient,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 52),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45),
                        width: 2.5,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 44,
                      backgroundColor: Colors.white,
                      child: Text(
                        widget.name.isNotEmpty
                            ? widget.name[0].toUpperCase()
                            : 'T',
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          color: primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    profile.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      profile.specialty,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          title: const Text(
            'My Profile',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _card(
                  Row(
                    children: [
                      Icon(
                        profile.approvalStatus == 'approved'
                            ? Icons.verified_outlined
                            : Icons.hourglass_top_rounded,
                        color:
                            profile.approvalStatus == 'approved'
                                ? Colors.green
                                : Colors.orange,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Application: ${profile.approvalStatus.toUpperCase()}',
                            ),
                            Text(
                              profile.approvalStatus == 'approved'
                                  ? 'Your services can appear to customers while available.'
                                  : profile.approvalStatus == 'rejected'
                                  ? (profile.approvalRejectionReason.isEmpty
                                      ? 'Update your details and resubmit for review.'
                                      : profile.approvalRejectionReason)
                                  : 'Verify your email and wait for Admin review before taking bookings.',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.blueGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (profile.approvalStatus == 'rejected')
                        TextButton(
                          onPressed: _resubmitApplication,
                          child: const Text('Resubmit'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Stats
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _stat(
                        '${profile.averageRating} (${profile.reviewCount})',
                        'Rating / reviews',
                        Colors.amber,
                        Icons.star,
                      ),
                      _stat(
                        '${profile.completedJobs}',
                        'Jobs',
                        Colors.green,
                        Icons.done_all,
                      ),
                      _stat(
                        _badgeLabel(profile.badgeStatus),
                        'Badge',
                        primary,
                        Icons.work_history,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ProfessionalReviewsSection(
                  key: ValueKey(_reviewsRevision),
                  professionalId: widget.professionalId,
                ),
                const SizedBox(height: 12),
                // Info
                _card(
                  Column(
                    children: [
                      _infoRow(Icons.person_outline, 'Name', profile.name),
                      _infoRow(
                        Icons.badge_outlined,
                        'Technician ID',
                        profile.technicianId,
                      ),
                      _infoRow(
                        Icons.work_outline,
                        'Specialty',
                        profile.specialty,
                      ),
                      _infoRow(
                        Icons.phone_outlined,
                        'Phone',
                        profile.phone.isEmpty ? 'Not provided' : profile.phone,
                      ),
                      _infoRow(
                        Icons.location_on_outlined,
                        'Location',
                        [profile.area, profile.city]
                                .where((value) => value.isNotEmpty)
                                .join(', ')
                                .isEmpty
                            ? 'Not provided'
                            : [
                              profile.area,
                              profile.city,
                            ].where((value) => value.isNotEmpty).join(', '),
                      ),
                      _infoRow(
                        Icons.workspace_premium_outlined,
                        'Experience',
                        profile.experienceYears == null
                            ? 'Not provided'
                            : '${profile.experienceYears} years',
                      ),
                      _infoRow(
                        Icons.handyman_outlined,
                        'Skills',
                        profile.skills.isEmpty
                            ? 'Not provided'
                            : profile.skills.join(', '),
                      ),
                      _infoRow(
                        Icons.payments_outlined,
                        'Rate',
                        profile.serviceRates,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Bio
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'About',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: dark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Professional profile managed through ServO.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black54,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Settings
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: dark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _switchRow(
                        'Available for Jobs',
                        Icons.work_outline,
                        _isAvailable,
                        _setAvailability,
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _setPassword,
                        icon: const Icon(Icons.lock_reset_outlined),
                        label: const Text('Set or change password'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Switch role
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => const DemoLoginScreen(role: 'customer'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.swap_horiz, color: primary),
                    label: const Text(
                      'Switch to Customer View',
                      style: TextStyle(color: primary),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _logout,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade400,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.logout),
                    label: const Text('Logout', style: TextStyle(fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'ServO v1.0.0 — Technician Dashboard',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _badgeLabel(String status) {
    switch (status) {
      case 'assigned':
        return 'Verified';
      case 'pending':
        return 'Verification pending';
      default:
        return 'Not verified';
    }
  }

  Widget _stat(String value, String label, Color color, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }

  Widget _card(Widget child) {
    return ServoCard(
      padding: const EdgeInsets.all(18),
      radius: 18,
      child: child,
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: ServoColors.backgroundSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: ServoColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: ServoColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchRow(
    String label,
    IconData icon,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ),
          Switch(value: value, onChanged: onChanged, activeThumbColor: primary),
        ],
      ),
    );
  }
}
