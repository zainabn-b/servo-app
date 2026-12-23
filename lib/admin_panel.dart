import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'customer/customer_notifications_page.dart';
import 'ui/servo_theme.dart';

class AdminPanelShell extends StatefulWidget {
  final String userId;
  const AdminPanelShell({super.key, required this.userId});

  @override
  State<AdminPanelShell> createState() => _AdminPanelShellState();
}

class _AdminPanelShellState extends State<AdminPanelShell> {
  int _selected = 0;
  int _refreshVersion = 0;
  static const navy = Color(0xFF142B55);
  static const blue = Color(0xFF1769E8);
  static const pale = Color(0xFFEAF3FF);
  static const ink = Color(0xFF172B4D);

  static const _items = <_AdminNavItem>[
    _AdminNavItem('Dashboard', Icons.dashboard_rounded),
    _AdminNavItem('Manage Customers', Icons.people_alt_rounded),
    _AdminNavItem('Manage Technicians', Icons.engineering_rounded),
    _AdminNavItem('Manage Orders', Icons.shopping_bag_rounded),
    _AdminNavItem('Reports & Analytics', Icons.analytics_rounded),
    _AdminNavItem('Badge Requests', Icons.verified_user_rounded),
    _AdminNavItem('Reports Management', Icons.flag_rounded),
    _AdminNavItem('Manage Services', Icons.home_repair_service_rounded),
    _AdminNavItem('Warnings', Icons.warning_amber_rounded),
    _AdminNavItem('Notifications', Icons.notifications_active_rounded),
    _AdminNavItem('Settings', Icons.settings_rounded),
    _AdminNavItem('Admin Profile', Icons.account_circle_rounded),
    _AdminNavItem('Warranty Claims', Icons.verified_rounded),
    _AdminNavItem('Customer App Preview', Icons.visibility_outlined),
    _AdminNavItem('Technician App Preview', Icons.engineering_outlined),
    _AdminNavItem('Customer Reviews', Icons.rate_review_outlined),
    _AdminNavItem('Service Warranties', Icons.verified_rounded),
    _AdminNavItem('Logout', Icons.logout_rounded),
  ];

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Logout?'),
            content: const Text(
              'Are you sure you want to sign out of ServO Admin?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Logout'),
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

  void _select(int index) {
    if (index == _items.length - 1) {
      _logout();
      return;
    }
    setState(() => _selected = index);
    if (MediaQuery.of(context).size.width < 900 && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;
        return Scaffold(
          backgroundColor: pale,
          drawer:
              desktop
                  ? null
                  : Drawer(
                    backgroundColor: navy,
                    child: SafeArea(child: _sidebar()),
                  ),
          body: Row(
            children: [
              if (desktop) SizedBox(width: 235, child: _sidebar()),
              Expanded(
                child: Column(
                  children: [
                    _topBar(desktop, () => setState(() => _refreshVersion++)),
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.fromLTRB(
                          desktop ? 18 : 10,
                          4,
                          desktop ? 18 : 10,
                          14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: ServoColors.border),
                          boxShadow: [
                            BoxShadow(
                              color: ServoColors.primary.withValues(alpha: .07),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _AdminPage(
                          key: ValueKey('$_selected-$_refreshVersion'),
                          index: _selected,
                          userId: widget.userId,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sidebar() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF071A3D), Color(0xFF142B55), Color(0xFF1D3D70)],
      ),
    ),
    child: Column(
      children: [
        const SizedBox(height: 22),
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Icon(
            Icons.home_repair_service_rounded,
            color: Color(0xFF63B3FF),
            size: 34,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'ServO',
          style: TextStyle(
            color: Colors.white,
            fontSize: 25,
            fontWeight: FontWeight.w900,
          ),
        ),
        const Text(
          'ADMIN PANEL',
          style: TextStyle(
            color: Color(0xFFBBD7FF),
            fontSize: 9,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 24),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            itemCount: _items.length,
            itemBuilder: (context, i) {
              final selected = _selected == i;
              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _select(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? blue : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow:
                          selected
                              ? [
                                BoxShadow(
                                  color: blue.withValues(alpha: .25),
                                  blurRadius: 12,
                                ),
                              ]
                              : [],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _items[i].icon,
                          size: 18,
                          color:
                              selected ? Colors.white : const Color(0xFFC7D8F3),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _items[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color:
                                  selected
                                      ? Colors.white
                                      : const Color(0xFFDCE8FA),
                              fontSize: 11.5,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 18),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: Color(0xFFB9D8FF),
                child: Icon(Icons.person, color: navy),
              ),
              SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Administrator',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Supabase Admin',
                      style: TextStyle(color: Color(0xFFBBD7FF), fontSize: 9),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _topBar(bool desktop, VoidCallback refresh) => Container(
    height: 78,
    padding: EdgeInsets.symmetric(horizontal: desktop ? 24 : 12),
    child: Row(
      children: [
        if (!desktop)
          Builder(
            builder:
                (context) => IconButton(
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const Icon(Icons.menu_rounded, color: navy),
                ),
          ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _items[_selected].label == 'Dashboard'
                    ? 'Welcome Back, Admin 👋'
                    : _items[_selected].label,
                style: const TextStyle(
                  color: ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                "Here's what's happening in your ServO platform.",
                style: TextStyle(color: Color(0xFF718096), fontSize: 11),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: refresh,
          tooltip: 'Refresh page',
          icon: const Icon(Icons.refresh_rounded, color: blue),
        ),
        const CircleAvatar(
          radius: 18,
          backgroundColor: Color(0xFFDCEAFF),
          child: Icon(Icons.admin_panel_settings, color: blue),
        ),
        const SizedBox(width: 8),
      ],
    ),
  );
}

class _AdminNavItem {
  final String label;
  final IconData icon;
  const _AdminNavItem(this.label, this.icon);
}

class _AdminPage extends StatelessWidget {
  final int index;
  final String userId;
  const _AdminPage({super.key, required this.index, required this.userId});

  @override
  Widget build(BuildContext context) {
    switch (index) {
      case 0:
        return _AdminDashboardPage();
      case 1:
        return _RecordsPage(
          title: 'Customers',
          table: 'profiles',
          filters: const {'role': 'customer'},
          columns: const [
            'customer_number',
            'name',
            'email',
            'whatsapp',
            'city',
            'area',
            'is_test_account',
            'is_disabled',
            'created_at',
          ],
        );
      case 2:
        return _RecordsPage(
          title: 'Technicians',
          table: 'profiles',
          filters: const {'role': 'professional'},
          columns: const [
            'professional_number',
            'name',
            'email',
            'whatsapp',
            'city',
            'area',
            'skills',
            'base_price',
            'approval_status',
            'availability_status',
            'experience_years',
            'email_confirmed',
            'is_test_account',
            'is_disabled',
            'created_at',
          ],
          action: _RecordAction.warningIssue,
        );
      case 3:
        return _RecordsPage(
          title: 'Orders',
          table: 'orders',
          columns: const [
            'service_name',
            'category_name',
            'status',
            'workflow_status',
            'service_started_at',
            'arrived_at',
            'work_completion_submitted_at',
            'customer_confirmed_at',
            'customer_name',
            'professional_name',
            'price_offer',
            'created_at',
          ],
          action: _RecordAction.legacyCompletion,
        );
      case 4:
        return _AnalyticsPage();
      case 5:
        return _RecordsPage(
          title: 'Badge Requests',
          table: 'professional_badge_requests',
          columns: const ['professional_id', 'status', 'requested_at'],
          action: _RecordAction.badge,
        );
      case 6:
        return _RecordsPage(
          title: 'Reports',
          table: 'reports',
          columns: const [
            'reporter_name',
            'reported_profile_name',
            'reason',
            'details',
            'reported_order_id',
            'status',
            'created_at',
            'reviewed_at',
          ],
          action: _RecordAction.report,
        );
      case 7:
        return _RecordsPage(
          title: 'Services',
          table: 'services',
          columns: const [
            'service_name',
            'category_name',
            'price',
            'currency_code',
            'is_active',
            'professional_id',
            'created_at',
          ],
          action: _RecordAction.service,
        );
      case 8:
        return _RecordsPage(
          title: 'Warnings',
          table: 'warnings',
          columns: const [
            'message',
            'professional_id',
            'sent_by',
            'report_id',
            'created_at',
            'dismissed_at',
          ],
        );
      case 9:
        return UserNotificationsPage(userId: userId);
      case 10:
        return _SettingsPage();
      case 11:
        return _AdminProfilePage(userId: userId);
      case 12:
        return _RecordsPage(
          title: 'Warranty Claims',
          table: 'warranty_claims',
          columns: const [
            'warranty_id',
            'customer_id',
            'details',
            'status',
            'created_at',
          ],
          action: _RecordAction.warrantyClaim,
        );
      case 13:
        return const _RolePanelPreview(role: 'Customer');
      case 14:
        return const _RolePanelPreview(role: 'Technician');
      case 15:
        return _RecordsPage(
          title: 'Customer Reviews',
          table: 'reviews',
          columns: const [
            'customer_name',
            'professional_name',
            'order_id',
            'rating',
            'review_text',
            'created_at',
          ],
        );
      case 16:
        return _RecordsPage(
          title: 'Service Warranties',
          table: 'service_warranties_with_status',
          columns: const [
            'warranty_number',
            'order_id',
            'customer_id',
            'professional_id',
            'service_details',
            'duration_days',
            'work_completed_at',
            'expires_at',
            'status',
            'warranty_terms',
          ],
        );
      default:
        return const Center(child: Text('Choose a page from the sidebar.'));
    }
  }
}

class _AdminStatusPill extends StatelessWidget {
  final bool active;
  const _AdminStatusPill({required this.active});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: active ? const Color(0xFFDDF7EB) : const Color(0xFFFFE4E4),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      active ? 'Active' : 'Inactive',
      style: TextStyle(
        color: active ? const Color(0xFF168453) : const Color(0xFFD54444),
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _RolePanelPreview extends StatefulWidget {
  final String role;
  const _RolePanelPreview({required this.role});

  @override
  State<_RolePanelPreview> createState() => _RolePanelPreviewState();
}

class _RolePanelPreviewState extends State<_RolePanelPreview> {
  late Future<List<Map<String, dynamic>>> _profilesFuture;

  @override
  void initState() {
    super.initState();
    _profilesFuture = _loadProfiles();
  }

  Future<List<Map<String, dynamic>>> _loadProfiles() async {
    final expectedRole =
        widget.role == 'Customer' ? 'customer' : 'professional';
    final rows = await Supabase.instance.client.rpc('admin_list_profiles');
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .where((row) => row['role'] == expectedRole)
        .toList();
  }

  void _openManagement() {
    final shell = context.findAncestorStateOfType<_AdminPanelShellState>();
    shell?._select(widget.role == 'Customer' ? 1 : 2);
  }

  @override
  Widget build(BuildContext context) {
    final technician = widget.role == 'Technician';
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
          color: const Color(0xFFE8F1FF),
          child: Text(
            'ADMIN READ-ONLY VIEW • Signed in as Admin; no customer or technician actions are submitted.',
            style: const TextStyle(
              color: Color(0xFF1769E8),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _profilesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Could not load live account data.'),
                        const SizedBox(height: 8),
                        Text(
                          snapshot.error.toString(),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed:
                              () => setState(
                                () => _profilesFuture = _loadProfiles(),
                              ),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final profiles = snapshot.data ?? const [];
              return ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  Text(
                    '${widget.role} panel account view',
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF142B55),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '${profiles.length} live ${widget.role.toLowerCase()} accounts',
                    style: const TextStyle(color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: _openManagement,
                      icon: const Icon(Icons.manage_accounts_outlined),
                      label: Text('Open Manage ${widget.role}s'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (profiles.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No live accounts found. No sample entries are shown.',
                        ),
                      ),
                    )
                  else
                    ...profiles.map((profile) {
                      final name = (profile['name'] as String?)?.trim();
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFEAF3FF),
                            child: Icon(
                              technician
                                  ? Icons.engineering_outlined
                                  : Icons.person_outline,
                              color: const Color(0xFF1769E8),
                            ),
                          ),
                          title: Text(
                            name?.isNotEmpty == true
                                ? name!
                                : 'Unnamed account',
                          ),
                          subtitle: Text(
                            [
                              profile['email']?.toString(),
                              profile['is_disabled'] == true
                                  ? 'Disabled'
                                  : 'Active',
                            ].whereType<String>().join(' • '),
                          ),
                          trailing: const Icon(Icons.visibility_outlined),
                          onTap: _openManagement,
                        ),
                      );
                    }),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AdminDashboardPage extends StatefulWidget {
  @override
  State<_AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<_AdminDashboardPage> {
  late Future<Map<String, int>> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = _stats();
  }

  Future<int> _countRows(
    SupabaseClient db,
    String table, {
    String? filterColumn,
    String? filterValue,
  }) async {
    const pageSize = 1000;
    var offset = 0;
    var count = 0;
    while (true) {
      dynamic query = db.from(table).select('id');
      if (filterColumn != null && filterValue != null) {
        query = query.eq(filterColumn, filterValue);
      }
      query = query.order('id', ascending: true);
      final rows = await query.range(offset, offset + pageSize - 1);
      count += (rows as List).length;
      if (rows.length < pageSize) return count;
      offset += pageSize;
    }
  }

  Future<Map<String, int>> _stats() async {
    final db = Supabase.instance.client;
    final profileRows = await db.rpc('admin_list_profiles') as List;
    final profiles =
        profileRows
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
    final results = await Future.wait([
      _countRows(db, 'orders'),
      _countRows(db, 'reports', filterColumn: 'status', filterValue: 'pending'),
    ]);
    final trendRows = await db
        .from('orders')
        .select('created_at')
        .order('created_at', ascending: false)
        .limit(500);
    final now = DateTime.now();
    final months = List.generate(6, (index) {
      final date = DateTime(now.year, now.month - 5 + index);
      final count =
          (trendRows as List).where((row) {
            final created = DateTime.tryParse(
              row['created_at']?.toString() ?? '',
            );
            return created != null &&
                created.year == date.year &&
                created.month == date.month;
          }).length;
      return count;
    });
    return {
      'Customers': profiles.where((row) => row['role'] == 'customer').length,
      'Technicians':
          profiles.where((row) => row['role'] == 'professional').length,
      'Orders': results[0],
      'Pending Reports': results[1],
      for (var i = 0; i < months.length; i++) ...{'Trend $i': months[i]},
    };
  }

  void _refresh() => setState(() => _statsFuture = _stats());

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, int>>(
    future: _statsFuture,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _ErrorState(error: snapshot.error.toString(), onRetry: _refresh);
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final stats = snapshot.data!;
      return ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF12366E), Color(0xFF2475E8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Platform Overview',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Monitor activity and manage your ServO marketplace.',
                        style: TextStyle(
                          color: Color(0xFFDCEAFF),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 12),
                CircleAvatar(
                  radius: 25,
                  backgroundColor: Color(0x33FFFFFF),
                  child: Icon(
                    Icons.insights_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, c) {
              final count =
                  c.maxWidth > 800
                      ? 4
                      : c.maxWidth > 500
                      ? 2
                      : 1;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: count,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.65,
                children: [
                  _StatCard(
                    title: 'Total Customers',
                    value: '${stats['Customers']}',
                    icon: Icons.people_alt_rounded,
                    tint: const Color(0xFFE2EDFF),
                    onTap: () => _openAdminPage(context, 1),
                  ),
                  _StatCard(
                    title: 'Technicians',
                    value: '${stats['Technicians']}',
                    icon: Icons.engineering_rounded,
                    tint: const Color(0xFFE4F7F1),
                    onTap: () => _openAdminPage(context, 2),
                  ),
                  _StatCard(
                    title: 'Total Orders',
                    value: '${stats['Orders']}',
                    icon: Icons.shopping_bag_rounded,
                    tint: const Color(0xFFFFF2DC),
                    onTap: () => _openAdminPage(context, 3),
                  ),
                  _StatCard(
                    title: 'Pending Reports',
                    value: '${stats['Pending Reports']}',
                    icon: Icons.flag_rounded,
                    tint: const Color(0xFFFFE8E8),
                    onTap: () => _openAdminPage(context, 6),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final chart = _OrdersTrendCard(stats: stats);
              final actions = _QuickActionsCard(
                onOpen: (index) => _openAdminPage(context, index),
              );
              if (constraints.maxWidth < 700) {
                return Column(
                  children: [chart, const SizedBox(height: 14), actions],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: chart),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: actions),
                ],
              );
            },
          ),
        ],
      );
    },
  );
}

class _RecordsPage extends StatefulWidget {
  final String title;
  final String table;
  final Map<String, String> filters;
  final List<String> columns;
  final _RecordAction action;
  const _RecordsPage({
    required this.title,
    required this.table,
    this.filters = const {},
    required this.columns,
    this.action = _RecordAction.none,
  });
  @override
  State<_RecordsPage> createState() => _RecordsPageState();
}

enum _RecordAction {
  none,
  badge,
  report,
  service,
  warningIssue,
  warrantyClaim,
  legacyCompletion,
}

class _RecordsPageState extends State<_RecordsPage> {
  late Future<List<Map<String, dynamic>>> _future;
  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  String _statusFilter = 'All Status';
  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    if (widget.table == 'profiles') {
      dynamic rows;
      try {
        rows = await client.rpc('admin_list_profiles_v2');
      } catch (_) {
        // The existing hosted project may not have the optional city/price migration yet.
        rows = await client.rpc('admin_list_profiles');
      }
      final role = widget.filters['role'];
      return (rows as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((row) => role == null || row['role'] == role)
          .toList();
    }

    final selection = switch (widget.table) {
      'orders' =>
        'id, customer_id, professional_id, service_name, category_name, '
            'status, workflow_status, price_offer, currency_code, service_hours, service_started_at, '
            'arrived_at, work_completion_submitted_at, customer_confirmed_at, created_at',
      'reviews' =>
        'id, order_id, customer_id, professional_id, rating, review_text, created_at',
      'reports' =>
        'id, reporter_id, reported_profile_id, reported_order_id, reason, '
            'details, status, created_at, reviewed_by, reviewed_at',
      _ => '*',
    };
    dynamic query = client.from(widget.table).select(selection);
    for (final entry in widget.filters.entries) {
      query = query.eq(entry.key, entry.value);
    }
    final orderColumn =
        widget.table == 'professional_badge_requests'
            ? 'requested_at'
            : 'created_at';
    final rows = await query.order(orderColumn, ascending: false).limit(100);
    final records =
        (rows as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

    if (widget.table == 'orders' &&
        widget.action == _RecordAction.legacyCompletion) {
      final candidates =
          await client.rpc('admin_list_legacy_completion_candidates') as List;
      final rowsById = <String, Map<String, dynamic>>{
        for (final record in records) record['id'].toString(): record,
      };
      for (final value in candidates) {
        final candidate = Map<String, dynamic>.from(value as Map);
        candidate['legacy_completion_candidate'] = true;
        final id = candidate['id'].toString();
        if (rowsById.containsKey(id)) {
          rowsById[id]!['legacy_completion_candidate'] = true;
        } else {
          records.add(candidate);
          rowsById[id] = candidate;
        }
      }
    }

    if (widget.table != 'orders' &&
        widget.table != 'reports' &&
        widget.table != 'reviews') {
      return records;
    }

    final profileRows = await client.rpc('admin_list_profiles') as List;
    final profileNames = <String, String>{
      for (final value in profileRows)
        if (value is Map)
          value['profile_id'].toString():
              (value['name']?.toString().trim().isNotEmpty == true
                  ? value['name'].toString().trim()
                  : value['email']?.toString().trim().isNotEmpty == true
                  ? value['email'].toString().trim()
                  : value['profile_id'].toString()),
    };

    String profileName(dynamic id) {
      if (id == null) return '—';
      final profileId = id.toString();
      return profileNames[profileId] ?? profileId;
    }

    for (final record in records) {
      if (widget.table == 'orders' || widget.table == 'reviews') {
        record['customer_name'] = profileName(record['customer_id']);
        record['professional_name'] = profileName(record['professional_id']);
      } else {
        record['reporter_name'] = profileName(record['reporter_id']);
        record['reported_profile_name'] = profileName(
          record['reported_profile_id'],
        );
      }
    }
    return records;
  }

  void _refresh() => setState(() => _future = _load());

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _searchRows(List<Map<String, dynamic>> rows) {
    final query = _search.trim().toLowerCase();
    return rows.where((row) {
      final matchesText =
          query.isEmpty ||
          row.values.any(
            (value) =>
                value != null && value.toString().toLowerCase().contains(query),
          );
      final matchesStatus =
          _statusFilter == 'All Status' ||
          (row.containsKey('is_disabled') &&
              (row['is_disabled'] == true ? 'Inactive' : 'Active') ==
                  _statusFilter) ||
          row['status']?.toString().toLowerCase() ==
              _statusFilter.toLowerCase() ||
          row['approval_status']?.toString().toLowerCase() ==
              _statusFilter.toLowerCase();
      return matchesText && matchesStatus;
    }).toList();
  }

  Future<void> _exportRows(List<Map<String, dynamic>> rows) async {
    final fields = widget.columns;
    String cell(dynamic value) =>
        '"${(value?.toString() ?? '').replaceAll('"', '""')}"';
    final csv = <String>[fields.map(cell).join(',')];
    csv.addAll(
      rows.map((row) => fields.map((field) => cell(row[field])).join(',')),
    );
    await Clipboard.setData(ClipboardData(text: csv.join('\n')));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('CSV copied. Paste it into Excel or Sheets.'),
        ),
      );
    }
  }

  Future<void> _editTechnician(Map<String, dynamic> row) async {
    final name = TextEditingController(text: row['name']?.toString() ?? '');
    final phone = TextEditingController(
      text: row['whatsapp']?.toString() ?? '',
    );
    final city = TextEditingController(text: row['city']?.toString() ?? '');
    final area = TextEditingController(text: row['area']?.toString() ?? '');
    final price = TextEditingController(
      text: row['base_price']?.toString() ?? '',
    );
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Update technician'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                TextField(
                  controller: phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone / WhatsApp',
                  ),
                ),
                TextField(
                  controller: city,
                  decoration: const InputDecoration(
                    labelText: 'Location / City',
                  ),
                ),
                TextField(
                  controller: area,
                  decoration: const InputDecoration(
                    labelText: 'Area / Neighborhood',
                  ),
                ),
                TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Starting price',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.pop(context, {
                      'name': name.text.trim(),
                      'whatsapp': phone.text.trim(),
                      'city': city.text.trim(),
                      'area': area.text.trim(),
                      'base_price': price.text.trim(),
                    }),
                child: const Text('Save'),
              ),
            ],
          ),
    );
    name.dispose();
    phone.dispose();
    city.dispose();
    area.dispose();
    price.dispose();
    if (result == null || result['name']!.isEmpty) return;
    try {
      await Supabase.instance.client.functions.invoke(
        'admin-technicians',
        body: {'action': 'update', 'profile_id': row['profile_id'], ...result},
      );
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Technician updated.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Update failed: $error')));
      }
    }
  }

  Future<void> _addTechnician() async {
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final city = TextEditingController();
    final area = TextEditingController();
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Add technician'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Full name'),
                  ),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone / WhatsApp',
                    ),
                  ),
                  TextField(
                    controller: city,
                    decoration: const InputDecoration(
                      labelText: 'Location / City',
                    ),
                  ),
                  TextField(
                    controller: area,
                    decoration: const InputDecoration(
                      labelText: 'Area / Neighborhood',
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'An invitation email lets the technician set their own password. Their profile stays hidden until an Admin approves it.',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.pop(context, {
                      'name': name.text.trim(),
                      'email': email.text.trim(),
                      'whatsapp': phone.text.trim(),
                      'city': city.text.trim(),
                      'area': area.text.trim(),
                    }),
                child: const Text('Send invitation'),
              ),
            ],
          ),
    );
    name.dispose();
    email.dispose();
    phone.dispose();
    city.dispose();
    area.dispose();
    if (result == null) return;
    try {
      await Supabase.instance.client.functions.invoke(
        'admin-technicians',
        body: {'action': 'invite', ...result},
      );
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Invitation sent. The account stays pending until email verification and Admin approval.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add technician: $error')),
        );
      }
    }
  }

  Future<void> _reviewTechnician(
    Map<String, dynamic> row,
    String decision,
  ) async {
    if (row['email_confirmed'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'The technician must accept the invitation and verify their email first.',
          ),
        ),
      );
      return;
    }
    String? reason;
    if (decision == 'rejected') {
      final controller = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Decline technician application'),
              content: TextField(
                controller: controller,
                minLines: 2,
                maxLines: 4,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Reason to send to technician',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed:
                      () => Navigator.pop(context, controller.text.trim()),
                  child: const Text('Decline'),
                ),
              ],
            ),
      );
      controller.dispose();
      if (reason == null || reason.trim().isEmpty) return;
    }
    try {
      await Supabase.instance.client.rpc(
        'admin_review_professional_application',
        params: {
          'p_profile_id': row['profile_id'],
          'p_decision': decision,
          'p_rejection_reason': reason,
        },
      );
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Technician application $decision.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Review failed: $error')));
      }
    }
  }

  Future<void> _deleteTechnician(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Remove technician?'),
            content: Text(
              'This disables ${row['name'] ?? row['email']} account access and keeps existing orders/history.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Remove'),
              ),
            ],
          ),
    );
    if (ok != true) return;
    try {
      await Supabase.instance.client.functions.invoke(
        'admin-technicians',
        body: {'action': 'delete', 'profile_id': row['profile_id']},
      );
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Technician access disabled.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove technician: $error')),
        );
      }
    }
  }

  Widget _profileTable(List<Map<String, dynamic>> rows) =>
      SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFDCEAFF)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(const Color(0xFFF2F7FF)),
              columns: [
                ...widget.columns.map(
                  (field) => DataColumn(
                    label: Text(
                      _recordFieldLabel(field),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF142B55),
                      ),
                    ),
                  ),
                ),
                const DataColumn(
                  label: Text(
                    'Actions',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF142B55),
                    ),
                  ),
                ),
              ],
              rows:
                  rows
                      .map(
                        (row) => DataRow(
                          cells: [
                            ...widget.columns.map(
                              (field) => DataCell(
                                field == 'is_disabled'
                                    ? _AdminStatusPill(
                                      active: row['is_disabled'] != true,
                                    )
                                    : field == 'approval_status'
                                    ? _AdminStatusPill(
                                      active:
                                          row['approval_status'] == 'approved',
                                    )
                                    : Text(
                                      _recordFieldValue(row, field),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                              ),
                            ),
                            DataCell(
                              widget.filters['role'] == 'professional'
                                  ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Edit',
                                        onPressed: () => _editTechnician(row),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          color: Color(0xFF1769E8),
                                        ),
                                      ),
                                      if (row['approval_status'] != 'approved')
                                        IconButton(
                                          tooltip: 'Approve technician',
                                          onPressed:
                                              () => _reviewTechnician(
                                                row,
                                                'approved',
                                              ),
                                          icon: const Icon(
                                            Icons.verified_outlined,
                                            color: Colors.green,
                                          ),
                                        ),
                                      if (row['approval_status'] != 'rejected')
                                        IconButton(
                                          tooltip: 'Decline technician',
                                          onPressed:
                                              () => _reviewTechnician(
                                                row,
                                                'rejected',
                                              ),
                                          icon: const Icon(
                                            Icons.block_outlined,
                                            color: Colors.deepOrange,
                                          ),
                                        ),
                                      IconButton(
                                        tooltip: 'Remove',
                                        onPressed: () => _deleteTechnician(row),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ],
                                  )
                                  : const Icon(
                                    Icons.more_horiz,
                                    color: Colors.blueGrey,
                                  ),
                            ),
                          ],
                        ),
                      )
                      .toList(),
            ),
          ),
        ),
      );

  Future<void> _issueWarning(Map<String, dynamic> row) async {
    final controller = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Issue professional warning'),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Warning message',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Send warning'),
              ),
            ],
          ),
    );
    controller.dispose();
    if (message == null || message.isEmpty || !mounted) return;
    await _runAction(row, message);
  }

  Future<void> _approveLegacyCompletion(Map<String, dynamic> row) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Approve legacy order completion'),
            content: TextField(
              controller: controller,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'Evidence that the service was already completed',
                hintText:
                    'Describe the evidence reviewed (at least 20 characters).',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Approve legacy completion'),
              ),
            ],
          ),
    );
    controller.dispose();
    if (reason == null || reason.length < 20 || !mounted) return;

    try {
      await Supabase.instance.client.rpc(
        'admin_approve_legacy_order_completion',
        params: {
          'p_order_id': row['id'],
          'p_customer_id': row['customer_id'],
          'p_professional_id': row['professional_id'],
          'p_reason': reason,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Legacy completion approved with evidence.'),
        ),
      );
      _refresh();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not approve legacy completion: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _runAction(Map<String, dynamic> row, String decision) async {
    try {
      if (widget.action == _RecordAction.badge) {
        await Supabase.instance.client.rpc(
          'admin_decide_badge_request',
          params: {'p_request_id': row['id'], 'p_decision': decision},
        );
      } else if (widget.action == _RecordAction.report) {
        await Supabase.instance.client.rpc(
          'admin_moderate_report',
          params: {'p_report_id': row['id'], 'p_status': decision},
        );
      } else if (widget.action == _RecordAction.service) {
        await Supabase.instance.client.rpc(
          'admin_set_service_active',
          params: {
            'p_service_id': row['id'],
            'p_is_active': decision == 'true',
          },
        );
      } else if (widget.action == _RecordAction.warningIssue) {
        await Supabase.instance.client.rpc(
          'admin_issue_warning',
          params: {
            'p_professional_id': row['profile_id'],
            'p_message': decision,
            'p_report_id': null,
          },
        );
      } else if (widget.action == _RecordAction.warrantyClaim) {
        await Supabase.instance.client.rpc(
          'admin_review_warranty_claim',
          params: {'p_claim_id': row['id'], 'p_decision': decision},
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated successfully: $decision')),
      );
      _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Action failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _ErrorState(error: snapshot.error.toString(), onRetry: _refresh);
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final allRows = snapshot.data!;
      final rows = _searchRows(allRows);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF172B4D),
                    ),
                  ),
                ),
                Text(
                  '${rows.length} / ${allRows.length}',
                  style: const TextStyle(color: Colors.blueGrey, fontSize: 12),
                ),
                IconButton(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh, color: Color(0xFF1769E8)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final searchWidth =
                    constraints.maxWidth < 560
                        ? constraints.maxWidth
                        : constraints.maxWidth * 0.40;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: searchWidth,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _search = v),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: 'Search ${widget.title.toLowerCase()}...',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: constraints.maxWidth < 150
                          ? constraints.maxWidth
                          : 168,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _statusFilter,
                        decoration: InputDecoration(
                          labelText: 'Status',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: const [
                          'All Status',
                          'Active',
                          'Inactive',
                          'Pending',
                          'Completed',
                        ].map((status) => DropdownMenuItem(
                          value: status,
                          child: Text(status, overflow: TextOverflow.ellipsis),
                        )).toList(),
                        onChanged: (value) => setState(
                          () => _statusFilter = value ?? 'All Status',
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _exportRows(rows),
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Export'),
                    ),
                    if (widget.table == 'profiles' &&
                        widget.filters['role'] == 'professional')
                      FilledButton.icon(
                        onPressed: _addTechnician,
                        icon: const Icon(Icons.person_add_alt_1),
                        label: const Text('Add Technician'),
                      ),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child:
                rows.isEmpty
                    ? const Center(child: Text('No records found yet.'))
                    : widget.table == 'profiles'
                    ? _profileTable(rows)
                    : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 9),
                      itemBuilder: (context, i) {
                        final row = rows[i];
                        final title =
                            (row['name'] ??
                                    row['service_name'] ??
                                    row['title'] ??
                                    row['message'] ??
                                    row['reason'] ??
                                    widget.title)
                                .toString();
                        final subtitle = widget.columns
                            .where(
                              (c) =>
                                  c != 'name' &&
                                  c != 'service_name' &&
                                  c != 'message' &&
                                  (row[c] != null || c == 'price_offer'),
                            )
                            .map(
                              (c) =>
                                  '${_recordFieldLabel(c)}: '
                                  '${_recordFieldValue(row, c)}',
                            )
                            .join('  •  ');
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7FAFF),
                            border: Border.all(color: const Color(0xFFDCEAFF)),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: const Color(0xFFDCEAFF),
                                child: Icon(
                                  _iconFor(widget.table),
                                  color: const Color(0xFF1769E8),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF172B4D),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      subtitle.isEmpty
                                          ? 'ID: ${row['id'] ?? row['profile_id'] ?? '—'}'
                                          : subtitle,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.blueGrey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.action == _RecordAction.badge &&
                                  row['status'] == 'pending') ...[
                                IconButton(
                                  tooltip: 'Approve',
                                  onPressed: () => _runAction(row, 'assigned'),
                                  icon: const Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Reject',
                                  onPressed: () => _runAction(row, 'rejected'),
                                  icon: const Icon(
                                    Icons.cancel,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                              if (widget.action == _RecordAction.report &&
                                  row['status'] != 'resolved')
                                PopupMenuButton<String>(
                                  onSelected: (v) => _runAction(row, v),
                                  itemBuilder:
                                      (_) => const [
                                        PopupMenuItem(
                                          value: 'reviewed',
                                          child: Text('Mark reviewed'),
                                        ),
                                        PopupMenuItem(
                                          value: 'resolved',
                                          child: Text('Resolve report'),
                                        ),
                                      ],
                                ),
                              if (widget.action == _RecordAction.service)
                                IconButton(
                                  tooltip:
                                      row['is_active'] == true
                                          ? 'Deactivate service'
                                          : 'Activate service',
                                  onPressed:
                                      () => _runAction(
                                        row,
                                        row['is_active'] == true
                                            ? 'false'
                                            : 'true',
                                      ),
                                  icon: Icon(
                                    row['is_active'] == true
                                        ? Icons.toggle_on
                                        : Icons.toggle_off,
                                    color:
                                        row['is_active'] == true
                                            ? Colors.green
                                            : Colors.grey,
                                    size: 30,
                                  ),
                                ),
                              if (widget.table == 'profiles' &&
                                  widget.filters['role'] == 'professional') ...[
                                IconButton(
                                  tooltip: 'Edit technician',
                                  onPressed: () => _editTechnician(row),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    color: Color(0xFF1769E8),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove technician',
                                  onPressed: () => _deleteTechnician(row),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                              if (widget.action == _RecordAction.warningIssue)
                                IconButton(
                                  tooltip: 'Issue warning',
                                  onPressed: () => _issueWarning(row),
                                  icon: const Icon(
                                    Icons.warning_amber_rounded,
                                    color: Colors.orange,
                                  ),
                                ),
                              if (widget.action ==
                                      _RecordAction.legacyCompletion &&
                                  row['legacy_completion_candidate'] == true)
                                IconButton(
                                  tooltip: 'Review legacy completion evidence',
                                  onPressed:
                                      () => _approveLegacyCompletion(row),
                                  icon: const Icon(
                                    Icons.fact_check_outlined,
                                    color: Colors.deepOrange,
                                  ),
                                ),
                              if (widget.action ==
                                      _RecordAction.warrantyClaim &&
                                  row['status'] == 'pending')
                                PopupMenuButton<String>(
                                  tooltip: 'Review warranty claim',
                                  onSelected:
                                      (decision) => _runAction(row, decision),
                                  itemBuilder:
                                      (_) => const [
                                        PopupMenuItem(
                                          value: 'approved',
                                          child: Text('Approve claim'),
                                        ),
                                        PopupMenuItem(
                                          value: 'rejected',
                                          child: Text('Reject claim'),
                                        ),
                                      ],
                                ),
                            ],
                          ),
                        );
                      },
                    ),
          ),
        ],
      );
    },
  );
}

class _AnalyticsPage extends StatelessWidget {
  Future<List<Map<String, dynamic>>> _orders() async {
    final rows = await Supabase.instance.client
        .from('orders')
        .select('status, price_offer, currency_code, created_at')
        .order('created_at', ascending: false)
        .limit(500);
    return (rows as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _orders(),
    builder: (context, s) {
      if (s.hasError) return _ErrorState(error: s.error.toString());
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final orders = s.data!;
      final completed = orders.where((o) => o['status'] == 'completed').length;
      final totalsByCurrency = <String, double>{};
      for (final order in orders) {
        final amount = (order['price_offer'] as num?)?.toDouble();
        final currency = order['currency_code']?.toString().trim();
        if (amount == null || currency == null || currency.isEmpty) continue;
        totalsByCurrency.update(
          currency,
          (total) => total + amount,
          ifAbsent: () => amount,
        );
      }
      final currencyTotals =
          totalsByCurrency.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key));
      final totalLabel =
          currencyTotals.isEmpty
              ? '—'
              : currencyTotals
                  .map(
                    (entry) => '${entry.key} ${entry.value.toStringAsFixed(2)}',
                  )
                  .join(' · ');
      return ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Text(
            'Reports & Analytics',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: Color(0xFF172B4D),
            ),
          ),
          const SizedBox(height: 16),
          _StatCard(
            title: 'Orders loaded',
            value: '${orders.length}',
            icon: Icons.shopping_bag,
            tint: const Color(0xFFE2EDFF),
          ),
          const SizedBox(height: 10),
          _StatCard(
            title: 'Completed orders',
            value: '$completed',
            icon: Icons.task_alt,
            tint: const Color(0xFFE4F7F1),
          ),
          const SizedBox(height: 10),
          _StatCard(
            title: 'Total quoted value',
            value: totalLabel,
            icon: Icons.currency_exchange,
            tint: const Color(0xFFFFF2DC),
          ),
          const SizedBox(height: 10),
          const Text(
            'Values reflect the latest 500 orders visible to this admin account.',
            style: TextStyle(color: Colors.blueGrey, fontSize: 12),
          ),
        ],
      );
    },
  );
}

class _SettingsPage extends StatelessWidget {
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: Supabase.instance.client
        .from('platform_settings')
        .select('setting_key, setting_value, description')
        .order('setting_key'),
    builder: (context, s) {
      if (s.hasError) return _ErrorState(error: s.error.toString());
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final rows =
          (s.data as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
      return ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Text(
            'Platform Settings',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: Color(0xFF172B4D),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Settings are stored in Supabase. Add or edit them using the secured admin settings table.',
            style: TextStyle(color: Colors.blueGrey),
          ),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            const Text('No platform settings have been added yet.')
          else
            ...rows.map(
              (r) => Card(
                child: ListTile(
                  title: Text('${r['setting_key']}'),
                  subtitle: Text('${r['description'] ?? ''}'),
                  trailing: Text('${r['setting_value']}'),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _AdminProfilePage extends StatelessWidget {
  final String userId;
  const _AdminProfilePage({required this.userId});
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future:
        Supabase.instance.client
            .from('profiles')
            .select('id, name, whatsapp, role, created_at')
            .eq('id', userId)
            .maybeSingle(),
    builder: (context, s) {
      if (s.hasError) return _ErrorState(error: s.error.toString());
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final p = s.data;
      if (p == null) {
        return const Center(child: Text('Admin profile not found.'));
      }
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const CircleAvatar(
            radius: 42,
            backgroundColor: Color(0xFFDCEAFF),
            child: Icon(
              Icons.admin_panel_settings,
              size: 42,
              color: Color(0xFF1769E8),
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              p['name']?.toString().isNotEmpty == true
                  ? p['name'].toString()
                  : 'ServO Administrator',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
          ),
          const Center(
            child: Text(
              'Administrator',
              style: TextStyle(
                color: Color(0xFF1769E8),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 20),
          _InfoTile(
            label: 'Email',
            value: Supabase.instance.client.auth.currentUser?.email ?? '—',
          ),
          _InfoTile(label: 'Phone', value: p['whatsapp']?.toString() ?? '—'),
          _InfoTile(label: 'User ID', value: p['id'].toString()),
          _InfoTile(
            label: 'Created',
            value: p['created_at']?.toString() ?? '—',
          ),
        ],
      );
    },
  );
}

class _StatCard extends StatelessWidget {
  final String title, value;
  final IconData icon;
  final Color tint;
  final VoidCallback? onTap;
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.tint,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      hoverColor: ServoColors.backgroundSoft.withValues(alpha: 0.45),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: ServoColors.border),
          boxShadow: [
            BoxShadow(
              color: ServoColors.primary.withValues(alpha: .06),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: ServoColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: ServoColors.navy,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: ServoColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: ServoColors.textMuted,
              ),
          ],
        ),
      ),
    ),
  );
}

class _OrdersTrendCard extends StatelessWidget {
  final Map<String, int> stats;
  const _OrdersTrendCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    const monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final now = DateTime.now();
    final values = List.generate(6, (i) => stats['Trend $i'] ?? 0);
    final maxValue = values.fold<int>(
      0,
      (max, value) => value > max ? value : max,
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _adminCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Orders overview',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF172B4D),
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Orders created during the last 6 months',
            style: TextStyle(fontSize: 11, color: Colors.blueGrey),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(6, (i) {
                final month = DateTime(now.year, now.month - 5 + i);
                final barHeight =
                    maxValue == 0 ? 5.0 : 12.0 + 88.0 * values[i] / maxValue;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '${values[i]}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF61748F),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          height: barHeight,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF69B5FF), Color(0xFF1769E8)],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          monthNames[month.month - 1],
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF718096),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionsCard extends StatelessWidget {
  final ValueChanged<int> onOpen;
  const _QuickActionsCard({required this.onOpen});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: _adminCardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick actions',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Color(0xFF172B4D),
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'Jump straight to a workspace',
          style: TextStyle(fontSize: 11, color: Colors.blueGrey),
        ),
        const SizedBox(height: 14),
        _actionButton(Icons.people_alt_rounded, 'Manage customers', 1),
        const SizedBox(height: 8),
        _actionButton(Icons.engineering_rounded, 'Manage technicians', 2),
        const SizedBox(height: 8),
        _actionButton(Icons.receipt_long_rounded, 'Review orders', 3),
        const SizedBox(height: 8),
        _actionButton(Icons.analytics_rounded, 'View analytics', 4),
      ],
    ),
  );

  Widget _actionButton(IconData icon, String label, int page) => SizedBox(
    width: double.infinity,
    child: _QuickAction(icon: icon, label: label, onTap: () => onOpen(page)),
  );
}

BoxDecoration _adminCardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: ServoColors.border),
  boxShadow: [
    BoxShadow(
      color: ServoColors.primary.withValues(alpha: .06),
      blurRadius: 18,
      offset: const Offset(0, 6),
    ),
  ],
);

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 18),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      foregroundColor: const Color(0xFF1769E8),
      backgroundColor: const Color(0xFFF6F9FF),
      side: const BorderSide(color: Color(0xFFD7E5FA)),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    ),
  );
}

void _openAdminPage(BuildContext context, int index) {
  final shell = context.findAncestorStateOfType<_AdminPanelShellState>();
  shell?._select(index);
}

class _InfoTile extends StatelessWidget {
  final String label, value;
  const _InfoTile({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFF7FAFF),
    child: ListTile(
      title: Text(
        label,
        style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
      ),
      subtitle: Text(
        value,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: Color(0xFF172B4D),
        ),
      ),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  final String error;
  final VoidCallback? onRetry;
  const _ErrorState({required this.error, this.onRetry});
  @override
  Widget build(BuildContext context) => ServoStateView(
    icon: Icons.cloud_off_rounded,
    iconColor: ServoColors.danger,
    title: 'Could not load Supabase data',
    message: error,
    action:
        onRetry != null
            ? ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            )
            : null,
  );
}

IconData _iconFor(String table) => switch (table) {
  'profiles' => Icons.person_outline,
  'orders' => Icons.receipt_long,
  'services' => Icons.home_repair_service,
  'professional_badge_requests' => Icons.verified_user,
  'reports' => Icons.flag,
  'notifications' => Icons.notifications,
  _ => Icons.dataset,
};

String _recordFieldLabel(String field) => switch (field) {
  'customer_name' => 'Customer',
  'professional_name' => 'Professional',
  'reporter_name' => 'Reporter',
  'reported_profile_name' => 'Reported user',
  'price_offer' => 'Offer',
  'created_at' => 'Created',
  'reviewed_at' => 'Reviewed',
  _ => field
      .split('_')
      .map(
        (part) =>
            part.isEmpty
                ? part
                : '${part[0].toUpperCase()}${part.substring(1)}',
      )
      .join(' '),
};

String _recordFieldValue(Map<String, dynamic> row, String field) {
  if (field == 'price_offer') {
    final amount = row[field];
    if (amount is! num) return 'Not specified';
    final currency = row['currency_code']?.toString().trim() ?? '';
    return '${currency.isEmpty ? '' : '$currency '}${amount.toStringAsFixed(2)}';
  }
  if (field == 'is_disabled') {
    return row[field] == true ? 'Disabled' : 'Enabled';
  }
  if (field == 'is_test_account') {
    return row[field] == true ? 'Yes • Test account' : 'No';
  }
  return row[field]?.toString() ?? '—';
}
