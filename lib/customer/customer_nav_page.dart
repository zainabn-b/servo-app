import 'package:flutter/material.dart';

import '../ui/servo_theme.dart';
import 'customer_home_page.dart';
import 'customer_bookings_page.dart';
import 'customer_notifications_page.dart';
import 'customer_profile_page.dart';
import 'customer_saved_services_page.dart';

class CustomerNavPage extends StatefulWidget {
  final String userName;
  final String userId;
  final String userEmail;
  final String userPhone;

  const CustomerNavPage({
    super.key,
    required this.userName,
    required this.userId,
    required this.userEmail,
    required this.userPhone,
  });

  @override
  State<CustomerNavPage> createState() => _CustomerNavPageState();
}

class _CustomerNavPageState extends State<CustomerNavPage> {
  int _selectedIndex = 0;
  final _bookingsKey = GlobalKey<CustomerBookingsPageState>();
  final _notificationsKey = GlobalKey<UserNotificationsPageState>();
  final _savedServicesKey = GlobalKey<CustomerSavedServicesPageState>();
  int _unreadNotificationCount = 0;

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      CustomerHomePage(
        userName: widget.userName,
        userId: widget.userId,
        userPhone: widget.userPhone,
      ),
      CustomerSavedServicesPage(
        key: _savedServicesKey,
        customerId: widget.userId,
        customerName: widget.userName,
        customerPhone: widget.userPhone,
      ),
      CustomerBookingsPage(key: _bookingsKey, userId: widget.userId),
      UserNotificationsPage(
        key: _notificationsKey,
        userId: widget.userId,
        onUnreadCountChanged: (count) {
          if (mounted) setState(() => _unreadNotificationCount = count);
        },
      ),
      CustomerProfilePage(userId: widget.userId),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() {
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
                  _navItem(Icons.home_rounded, 'Home', 0),
                  _navItem(Icons.bookmark_rounded, 'Saved', 1),
                  _navItem(Icons.receipt_long_rounded, 'Bookings', 2),
                  _navItem(
                    Icons.notifications_none_rounded,
                    'Alerts',
                    3,
                    badgeCount: _unreadNotificationCount,
                  ),
                  _navItem(Icons.person_rounded, 'Profile', 4),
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
          if (index == 1) _savedServicesKey.currentState?.reload();
          if (index == 2) _bookingsKey.currentState?.reload();
          if (index == 3) _notificationsKey.currentState?.reload();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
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
                      size: 22,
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
                  fontSize: 10.5,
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
}
