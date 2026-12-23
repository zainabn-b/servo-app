import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../ui/servo_theme.dart';
import 'technician_order.dart';
import 'technician_repository.dart';
import 'technician_requests_page.dart';
import 'technician_services_page.dart';
import 'technician_warranty_claims_page.dart';

class TechnicianHomePage extends StatefulWidget {
  final String name;
  final String professionalId;
  const TechnicianHomePage({
    super.key,
    required this.name,
    required this.professionalId,
  });

  @override
  State<TechnicianHomePage> createState() => TechnicianHomePageState();
}

class TechnicianHomePageState extends State<TechnicianHomePage> {
  static const Color primary = Color(0xFF1769E8);
  final _repository = TechnicianRepository();
  TechnicianDashboardData? _dashboard;
  bool _loading = true;
  String? _error;
  bool _isAvailable = true;
  bool _availabilitySaving = false;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dashboard = await _repository.fetchDashboard(widget.professionalId);
      final profile = await _repository.fetchProfile(widget.professionalId);
      if (!mounted) return;
      setState(() {
        _dashboard = dashboard;
        _isAvailable = profile.availabilityStatus == 'available';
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

  Future<void> reload() => _loadDashboard();

  Future<void> _setAvailability(bool available) async {
    if (_availabilitySaving || available == _isAvailable) return;
    final previous = _isAvailable;
    setState(() { _isAvailable = available; _availabilitySaving = true; });
    try {
      await _repository.setAvailability(available);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isAvailable = previous);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update availability: $error')));
    } finally {
      if (mounted) setState(() => _availabilitySaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1020),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: ServoHeroContainer(
                        padding: const EdgeInsets.all(20),
                        borderRadius: BorderRadius.circular(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _isAvailable
                                            ? 'YOU ARE ONLINE'
                                            : 'YOU ARE OFFLINE',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _isAvailable
                                            ? 'Ready for New Bookings'
                                            : 'Paused from New Bookings',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(
                                    Icons.engineering_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed:
                                  () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (_) => TechnicianServicesPage(
                                            professionalId:
                                                widget.professionalId,
                                          ),
                                    ),
                                  ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: primary,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 11,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              icon: const Icon(
                                Icons.home_repair_service_outlined,
                                size: 18,
                              ),
                              label: const Text(
                                'Manage My Services',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildDashboardContent(),
                    _buildQuickActions(),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardContent() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return ServoStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: ServoColors.danger,
        title: 'Could not load dashboard',
        message: _error!,
        action: ElevatedButton.icon(
          onPressed: _loadDashboard,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Retry'),
        ),
      );
    }
    return Column(children: [_buildStats(), _buildRecentRequests()]);
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      pinned: true,
      backgroundColor: Colors.white,
      elevation: 0,
      automaticallyImplyLeading: false,
      expandedHeight: 126,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: ServoColors.border)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 50, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ServoColors.borderStrong,
                        width: 1.5,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: primary,
                      child: Text(
                        widget.name.isEmpty
                            ? 'T'
                            : widget.name[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hello, ${widget.name} 👋',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            color: ServoColors.navy,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const Text(
                          'Technician Dashboard',
                          style: TextStyle(
                            fontSize: 12,
                            color: ServoColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap:
                        _availabilitySaving
                            ? null
                            : () => _setAvailability(!_isAvailable),
                    borderRadius: BorderRadius.circular(20),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color:
                            _isAvailable
                                ? ServoColors.successBg
                                : ServoColors.surfaceTint,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: (_isAvailable
                                  ? ServoColors.success
                                  : ServoColors.textMuted)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_availabilitySaving)
                            const SizedBox.square(
                              dimension: 10,
                              child: CircularProgressIndicator(strokeWidth: 1.5),
                            )
                          else
                            Icon(
                              Icons.circle,
                              color:
                                  _isAvailable
                                      ? ServoColors.success
                                      : ServoColors.textMuted,
                              size: 8,
                            ),
                          const SizedBox(width: 6),
                          Text(
                            _isAvailable ? 'Online' : 'Offline',
                            style: TextStyle(
                              fontSize: 12,
                              color:
                                  _isAvailable
                                      ? ServoColors.success
                                      : ServoColors.textSecondary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStats() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Overview',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  'Pending',
                  '${_dashboard?.pendingApplications ?? 0}',
                  Icons.pending_actions,
                  Colors.orange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statCard(
                  'Accepted',
                  '${_dashboard?.assignedOrders ?? 0}',
                  Icons.check_circle,
                  primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statCard(
                  'Completed',
                  '${_dashboard?.completedOrders ?? 0}',
                  Icons.done_all,
                  Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: _actionBtn(
              Icons.verified_user_outlined,
              'Warranty Claims (${_dashboard?.pendingWarrantyClaims ?? 0} pending)',
              const Color(0xFF9A5B00),
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TechnicianWarrantyClaimsPage(
                    professionalId: widget.professionalId,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String count, IconData icon, Color color) {
    return ServoCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
      radius: 16,
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 10),
          Text(
            count,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: ServoColors.navy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: ServoColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                  Icons.inbox_rounded,
                  'View Requests',
                  primary,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => TechnicianRequestsPage(
                            name: widget.name,
                            professionalId: widget.professionalId,
                          ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _actionBtn(
                  Icons.done_all_rounded,
                  'Completed Jobs',
                  Colors.green,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => CompletedJobsPage(
                            name: widget.name,
                            professionalId: widget.professionalId,
                          ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return ServoCard(
      onTap: onTap,
      color: Colors.white,
      borderColor: color.withValues(alpha: 0.25),
      padding: const EdgeInsets.all(15),
      radius: 16,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: ServoColors.navy,
              ),
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 13,
            color: color.withValues(alpha: 0.7),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentRequests() {
    final recent = _dashboard?.recentOrders ?? const <TechnicianOrder>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent Requests',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              TextButton(
                onPressed:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => TechnicianRequestsPage(
                              name: widget.name,
                              professionalId: widget.professionalId,
                            ),
                      ),
                    ),
                child: const Text('View All', style: TextStyle(color: primary)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (recent.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No requests yet',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            ...recent.map((b) => _requestPreview(b)),
        ],
      ),
    );
  }

  Widget _requestPreview(TechnicianOrder booking) {
    return ServoCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      radius: 16,
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: booking.statusColor.withValues(alpha: 0.13),
            radius: 21,
            child: Icon(Icons.person_rounded, color: booking.statusColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.customerName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: ServoColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${booking.service} · ${booking.date}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ServoColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          ServoStatusPill(
            label: booking.statusLabel,
            color: booking.statusColor,
          ),
        ],
      ),
    );
  }
}

// ── Completed Jobs Page ──────────────────────────────────────
class CompletedJobsPage extends StatefulWidget {
  final String name;
  final String professionalId;
  const CompletedJobsPage({
    super.key,
    required this.name,
    required this.professionalId,
  });

  @override
  State<CompletedJobsPage> createState() => _CompletedJobsPageState();
}

class _CompletedJobsPageState extends State<CompletedJobsPage> {
  final _repository = TechnicianRepository();
  List<TechnicianOrder> _completed = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCompleted();
  }

  Future<void> _loadCompleted() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final completed = await _repository.fetchCompletedOrders(
        widget.professionalId,
      );
      if (!mounted) return;
      setState(() {
        _completed = completed;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FF),
      appBar: AppBar(
        title: const Text('Completed Jobs'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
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
                        'Could not load completed jobs: $_error',
                        textAlign: TextAlign.center,
                      ),
                      TextButton.icon(
                        onPressed: _loadCompleted,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
              : _completed.isEmpty
              ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.done_all, size: 60, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'No completed jobs yet',
                      style: TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  ],
                ),
              )
              : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _completed.length,
                itemBuilder:
                    (ctx, i) => _CompletedJobCard(booking: _completed[i]),
              ),
    );
  }
}

class _CompletedJobCard extends StatelessWidget {
  final TechnicianOrder booking;
  const _CompletedJobCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final priceOffer =
        booking.applicationStatus == 'accepted'
            ? booking.applicationPriceOffer ?? booking.priceOffer
            : booking.priceOffer;
    final priceLabel =
        priceOffer == null
            ? '—'
            : '${booking.currencyCode} ${priceOffer.toStringAsFixed(2)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Colors.green,
            child: Icon(Icons.done, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.customerName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                Text(
                  '${booking.service} · ${booking.category}',
                  style: const TextStyle(fontSize: 13, color: Colors.grey),
                ),
                Text(
                  'Scheduled service date: ${booking.date}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const Text(
                  'Completed',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                FutureBuilder<Map<String, dynamic>?>(
                  future:
                      Supabase.instance.client
                          .from('service_warranties_with_status')
                          .select('duration_days, expires_at, status')
                          .eq('order_id', booking.id)
                          .maybeSingle(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text(
                        'Could not load warranty details.',
                        style: TextStyle(color: Colors.red, fontSize: 11),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const LinearProgressIndicator(minHeight: 2);
                    }
                    final warranty = snapshot.data;
                    if (warranty == null) {
                      return const Text(
                        'No digital warranty is available.',
                        style: TextStyle(fontSize: 11),
                      );
                    }
                    final expiry =
                        DateTime.tryParse(
                          warranty['expires_at']?.toString() ?? '',
                        )?.toLocal();
                    return Text(
                      'Warranty: ${warranty['status']} · ${warranty['duration_days']} days · expires ${expiry?.toString().split(' ').first ?? 'unknown'}',
                      style: const TextStyle(
                        color: Color(0xFF1769E8),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Text(
            priceLabel,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Colors.green,
            ),
          ),
        ],
      ),
    );
  }
}
