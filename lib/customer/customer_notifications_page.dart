import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/servo_theme.dart';

class UserNotificationsPage extends StatefulWidget {
  final String userId;
  final ValueChanged<int>? onUnreadCountChanged;

  const UserNotificationsPage({
    super.key,
    required this.userId,
    this.onUnreadCountChanged,
  });

  @override
  State<UserNotificationsPage> createState() => UserNotificationsPageState();
}

class UserNotificationsPageState extends State<UserNotificationsPage> {
  List<Map<String, dynamic>> _notifications = [];
  final Set<String> _markingIds = {};
  bool _isLoading = true;
  String? _error;

  int get unreadCount =>
      _notifications
          .where((notification) => notification['read_at'] == null)
          .length;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      final rows = <Map<String, dynamic>>[];
      const pageSize = 100;
      var offset = 0;
      while (true) {
        final page = await client
            .from('notifications')
            .select('id,title,message,created_at,read_at')
            .eq('recipient_id', widget.userId)
            .order('created_at', ascending: false)
            .range(offset, offset + pageSize - 1);
        rows.addAll(page.map((row) => Map<String, dynamic>.from(row)));
        if (page.length < pageSize) break;
        offset += pageSize;
      }
      if (!mounted) return;
      setState(() {
        _notifications = rows;
        _isLoading = false;
      });
      widget.onUnreadCountChanged?.call(unreadCount);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _markAsRead(Map<String, dynamic> notification) async {
    final id = notification['id'].toString();
    if (notification['read_at'] != null || _markingIds.contains(id)) return;

    setState(() => _markingIds.add(id));
    try {
      await Supabase.instance.client
          .from('notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', id)
          .eq('recipient_id', widget.userId)
          .isFilter('read_at', null);
      if (!mounted) return;
      await reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not mark notification as read: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _markingIds.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: Colors.white,
        foregroundColor: ServoColors.navy,
        elevation: 0,
        actions: [
          if (unreadCount > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: ServoStatusPill(
                  label: '$unreadCount unread',
                  color: ServoColors.primary,
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: ServoColors.border),
        ),
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _errorState()
              : _notifications.isEmpty
              ? _emptyState()
              : RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                  itemCount: _notifications.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final notification = _notifications[index];
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: _notificationCard(notification),
                      ),
                    );
                  },
                ),
              ),
    );
  }

  Widget _errorState() {
    return ServoStateView(
      icon: Icons.cloud_off_rounded,
      iconColor: ServoColors.danger,
      title: 'Could not load notifications',
      message: _error!,
      action: ElevatedButton.icon(
        onPressed: reload,
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: const Text('Retry'),
      ),
    );
  }

  Widget _emptyState() {
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 90),
          ServoStateView(
            icon: Icons.notifications_none_rounded,
            title: 'You’re all caught up!',
            message:
                'Booking updates and important messages will appear here.',
          ),
        ],
      ),
    );
  }

  Widget _notificationCard(Map<String, dynamic> notification) {
    final isUnread = notification['read_at'] == null;
    final id = notification['id'].toString();
    final title = notification['title']?.toString().trim();
    final message = notification['message']?.toString() ?? '';
    final createdAt = DateTime.tryParse(
      notification['created_at']?.toString() ?? '',
    );

    return ServoCard(
      onTap: isUnread ? () => _markAsRead(notification) : null,
      color: isUnread ? Colors.white : ServoColors.surfaceTint,
      borderColor: isUnread ? ServoColors.borderStrong : ServoColors.border,
      padding: const EdgeInsets.all(16),
      radius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient:
                  isUnread
                      ? ServoColors.accentGradient
                      : const LinearGradient(
                        colors: [Color(0xFFE5EEFF), Color(0xFFD9E8FF)],
                      ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              isUnread
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              color: isUnread ? Colors.white : ServoColors.primary,
              size: 21,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title?.isNotEmpty == true ? title! : 'Notification',
                        style: TextStyle(
                          color: ServoColors.navy,
                          fontSize: 14.5,
                          fontWeight:
                              isUnread ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (isUnread && !_markingIds.contains(id))
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: ServoColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (_markingIds.contains(id))
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  message,
                  style: const TextStyle(
                    color: ServoColors.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  createdAt == null
                      ? 'Date unavailable'
                      : _formatDate(createdAt),
                  style: const TextStyle(
                    color: ServoColors.textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '${local.year}-$month-$day · $hour:$minute $period';
  }
}
