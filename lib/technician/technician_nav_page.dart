import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/servo_theme.dart';
import 'technician_home_page.dart';
import 'technician_requests_page.dart';
import 'technician_profile_page.dart';
import '../customer/customer_notifications_page.dart';

class TechnicianNavPage extends StatefulWidget {
  final String technicianName;
  final String phone;
  final String professionalId;

  const TechnicianNavPage({
    super.key,
    required this.technicianName,
    required this.phone,
    required this.professionalId,
  });

  @override
  State<TechnicianNavPage> createState() => _TechnicianNavPageState();
}

class _TechnicianNavPageState extends State<TechnicianNavPage> {
  int _selectedIndex = 0;
  final _notificationsKey = GlobalKey<UserNotificationsPageState>();
  int _unreadNotificationCount = 0;
  final _homeKey = GlobalKey<TechnicianHomePageState>();
  final _requestsKey = GlobalKey<TechnicianRequestsPageState>();
  final _profileKey = GlobalKey<TechnicianProfilePageState>();

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      TechnicianHomePage(
        key: _homeKey,
        name: widget.technicianName,
        professionalId: widget.professionalId,
      ),
      TechnicianRequestsPage(
        key: _requestsKey,
        name: widget.technicianName,
        professionalId: widget.professionalId,
      ),
      UserNotificationsPage(
        key: _notificationsKey,
        userId: widget.professionalId,
        onUnreadCountChanged: (count) {
          if (mounted) setState(() => _unreadNotificationCount = count);
        },
      ),
      TechnicianProfilePage(
        key: _profileKey,
        name: widget.technicianName,
        phone: widget.phone,
        professionalId: widget.professionalId,
      ),
    ];
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text('Logout'),
            content: const Text('Are you sure you want to logout?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1769E8),
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (confirm != true || !mounted) return;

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
      backgroundColor: ServoColors.background,
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: _buildNav(),
    );
  }

  Widget _buildNav() {
    return SafeArea(
      top: false,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: ServoColors.border),
                boxShadow: [
                  BoxShadow(
                    color: ServoColors.primary.withValues(alpha: 0.12),
                    blurRadius: 22,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _navItem(Icons.dashboard_rounded, 'Dashboard', 0),
                  _navItem(Icons.inbox_rounded, 'Requests', 1),
                  _navItem(
                    Icons.notifications_none_rounded,
                    'Alerts',
                    2,
                    badgeCount: _unreadNotificationCount,
                  ),
                  _navItem(Icons.person_rounded, 'Profile', 3),
                  _navLogout(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(
    IconData icon,
    String label,
    int index, {
    int badgeCount = 0,
  }) {
    final selected = _selectedIndex == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          setState(() => _selectedIndex = index);
          if (index == 0) _homeKey.currentState?.reload();
          if (index == 1) _requestsKey.currentState?.reload();
          if (index == 2) _notificationsKey.currentState?.reload();
          if (index == 3) _profileKey.currentState?.reload();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color:
                      selected
                          ? ServoColors.backgroundSoft
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      icon,
                      color:
                          selected
                              ? ServoColors.primary
                              : ServoColors.textMuted,
                      size: 21,
                    ),
                    if (badgeCount > 0)
                      Positioned(
                        right: -9,
                        top: -6,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: const BoxDecoration(
                            color: ServoColors.danger,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            badgeCount > 99 ? '99+' : '$badgeCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color:
                      selected ? ServoColors.primary : ServoColors.textMuted,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navLogout() {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _logout,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 2, vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Icon(
                  Icons.logout_rounded,
                  color: ServoColors.textMuted,
                  size: 21,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Logout',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: ServoColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
