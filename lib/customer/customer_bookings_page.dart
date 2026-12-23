import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/servo_theme.dart';
import 'customer_order.dart';
import 'customer_reviews.dart';

class CustomerBookingsPage extends StatefulWidget {
  final String userId;

  const CustomerBookingsPage({super.key, required this.userId});

  @override
  State<CustomerBookingsPage> createState() => CustomerBookingsPageState();
}

class CustomerBookingsPageState extends State<CustomerBookingsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<CustomerOrder> _orders = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    reload();
  }

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      final rows = await client
          .from('orders')
          .select(
            'id, professional_id, order_type, category_name, service_name, status, workflow_status, service_date, service_time, location, price_offer, currency_code, service_hours, created_at, warranty_duration_days, service_started_at, arrived_at, work_completion_submitted_at, customer_confirmed_at, completion_issue_report_id',
          )
          .eq('customer_id', widget.userId)
          .order('created_at', ascending: false);
      final orderRows =
          (rows as List)
              .map((row) => Map<String, dynamic>.from(row as Map))
              .toList();
      final professionalIds =
          orderRows
              .map((row) => row['professional_id'] as String?)
              .whereType<String>()
              .toSet();
      final profiles =
          professionalIds.isEmpty
              ? <Map<String, dynamic>>[]
              : await client
                  .from('profiles')
                  .select('id, name')
                  .inFilter('id', professionalIds.toList());
      final namesById = <String, String>{
        for (final profile in profiles)
          profile['id'] as String:
              (profile['name'] as String?)?.trim().isNotEmpty == true
                  ? (profile['name'] as String).trim()
                  : 'Professional',
      };
      final professionals =
          professionalIds.isEmpty
              ? <Map<String, dynamic>>[]
              : await client
                  .from('professionals')
                  .select('profile_id,professional_number')
                  .inFilter('profile_id', professionalIds.toList());
      final numbersById = <String, String>{
        for (final professional in professionals)
          professional['profile_id'].toString():
              (professional['professional_number']?.toString() ?? ''),
      };
      final customerProfile =
          await client
              .from('profiles')
              .select('name')
              .eq('id', widget.userId)
              .maybeSingle();
      final customerName = customerProfile?['name']?.toString().trim();
      final orders =
          orderRows
              .map(
                (row) => CustomerOrder.fromRow(
                  row,
                  professionalName:
                      namesById[row['professional_id']] ?? 'Professional',
                  professionalNumber: numbersById[row['professional_id']] ?? '',
                  customerName:
                      customerName?.isNotEmpty == true
                          ? customerName!
                          : 'Customer',
                ),
              )
              .toList();

      if (!mounted) return;
      setState(() {
        _orders = orders;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = error.toString();
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<CustomerOrder> _filterBookings(String? status) {
    return _orders
        .where(
          (order) =>
              status == null ||
              (status == 'pending'
                  ? order.status == 'pending' || order.status == 'waiting'
                  : status == 'active'
                  ? order.status == 'assigned' ||
                      order.status == 'awaiting_customer_confirmation'
                  : order.status == status),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      appBar: AppBar(
        title: const Text('My Bookings'),
        backgroundColor: Colors.white,
        foregroundColor: ServoColors.navy,
        automaticallyImplyLeading: false,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: ServoColors.border)),
            ),
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TabBar(
              controller: _tabController,
              labelColor: Colors.white,
              unselectedLabelColor: ServoColors.textSecondary,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: ServoColors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(text: 'All', height: 36),
                Tab(text: 'Pending', height: 36),
                Tab(text: 'Active', height: 36),
                Tab(text: 'Completed', height: 36),
                Tab(text: 'Cancelled', height: 36),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildList(null),
          _buildList('pending'),
          _buildList('active'),
          _buildList('completed'),
          _buildList('cancelled'),
        ],
      ),
    );
  }

  Widget _buildList(String? status) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ServoStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: ServoColors.danger,
        title: 'Could not load bookings',
        message: _error!,
        action: ElevatedButton.icon(
          onPressed: reload,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Retry'),
        ),
      );
    }

    final list = _filterBookings(status);
    if (list.isEmpty) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.14),
            ServoStateView(
              icon: Icons.receipt_long_rounded,
              title:
                  status == 'completed'
                      ? 'No completed bookings yet'
                      : status == 'cancelled'
                      ? 'No cancelled bookings'
                      : 'No bookings found',
              message:
                  status == 'completed'
                      ? 'Confirm Done from Active after checking the service.'
                      : status == 'cancelled'
                      ? 'Cancelled bookings will appear here.'
                      : 'Your service bookings will appear here once created.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: list.length,
        itemBuilder:
            (ctx, i) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: _BookingCard(booking: list[i], onStatusChanged: reload),
              ),
            ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final CustomerOrder booking;
  final VoidCallback onStatusChanged;

  const _BookingCard({required this.booking, required this.onStatusChanged});

  @override
  Widget build(BuildContext context) {
    return ServoCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(16),
      radius: 18,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BookingDetailPage(booking: booking),
          ),
        ).then((_) => onStatusChanged());
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  booking.professionalName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: ServoColors.navy,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ServoStatusPill(
                label: booking.statusLabel,
                color: booking.statusColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.work_outline,
                    size: 15,
                    color: ServoColors.primary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    booking.serviceName,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: ServoColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.category_outlined,
                    size: 15,
                    color: ServoColors.primary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    booking.categoryName,
                    style: const TextStyle(
                      fontSize: 13,
                      color: ServoColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: ServoColors.textMuted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  booking.scheduleLabel,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ServoColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 14,
                color: ServoColors.textMuted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  booking.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ServoColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                booking.priceLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: ServoColors.navy,
                  fontSize: 14.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Booking Detail Page ──────────────────────────────────────
class BookingDetailPage extends StatefulWidget {
  final CustomerOrder booking;
  const BookingDetailPage({super.key, required this.booking});

  @override
  State<BookingDetailPage> createState() => _BookingDetailPageState();
}

class _BookingDetailPageState extends State<BookingDetailPage> {
  CustomerOrder get booking => widget.booking;
  String get _currentStatusLabel => switch (_currentStatus) {
    'arrival_pin_verified' => 'Arrival PIN Verified',
    'arrived' => 'I Have Arrived',
    'awaiting_customer_confirmation' =>
      'Work Completed – Awaiting Customer Confirmation',
    'completed' => 'Completed',
    'assigned' => 'Assigned',
    'waiting' => 'Waiting',
    'pending' => 'Pending',
    'cancelled' => 'Cancelled',
    _ => booking.statusLabel,
  };
  final _otpController = TextEditingController();
  bool _checkingTechnician = false;
  bool _technicianVerified = false;
  bool _technicianArrived = false;
  bool _completionIssueReported = false;
  String _currentStatus = '';
  bool _legacyCompletionApproved = false;
  bool _submittingWarrantyClaim = false;
  int? _warrantyDurationDays;
  bool _isCompleting = false;
  bool _isCancelling = false;
  bool _isConfirmingCompletion = false;
  bool _isConfirmingCancellation = false;
  String? _acceptingApplicationId;
  Future<List<_OrderApplication>>? _applicationsFuture;
  Future<Map<String, dynamic>?>? _warrantyFuture;

  @override
  void initState() {
    super.initState();
    if (booking.orderType == 'customer_post' &&
        (booking.status == 'waiting' || booking.status == 'pending')) {
      _applicationsFuture = _loadApplications();
    }
    _technicianVerified = booking.serviceStartedAt != null;
    _technicianArrived = booking.arrivedAt != null;
    _completionIssueReported = booking.completionIssueReportId != null;
    _currentStatus = booking.workflowStatus;
    _warrantyDurationDays = booking.warrantyDurationDays;
    if (booking.status == 'assigned' ||
        booking.status == 'awaiting_customer_confirmation') {
      unawaited(_refreshCompletionState());
    }
    if (booking.status == 'completed') _warrantyFuture = _loadWarranty();
  }

  Future<Map<String, dynamic>?> _loadWarranty() async {
    final client = Supabase.instance.client;
    final row =
        await client
            .from('service_warranties_with_status')
            .select(
              'id, order_id, service_date, service_details, duration_days, expires_at, status, warranty_number, warranty_terms, work_completed_at',
            )
            .eq('order_id', booking.id)
            .maybeSingle();
    if (row == null) return null;
    final result = Map<String, dynamic>.from(row);
    final claim =
        await client
            .from('warranty_claims')
            .select(
              'status, details, created_at, professional_visit_date, professional_response, professional_responded_at',
            )
            .eq('warranty_id', row['id'])
            .maybeSingle();
    result['claim'] = claim == null ? null : Map<String, dynamic>.from(claim);
    return result;
  }

  Future<void> _submitWarrantyClaim(Map<String, dynamic> warranty) async {
    final controller = TextEditingController();
    var confirmsSameProblem = false;
    final details = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: const Text('Submit warranty claim'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Describe how the same issue has returned. The claim is available only during the active warranty period.',
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: controller,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 2000,
                        decoration: const InputDecoration(
                          labelText: 'Issue details',
                        ),
                        onChanged: (_) => setDialogState(() {}),
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: confirmsSameProblem,
                        onChanged:
                            (value) => setDialogState(
                              () => confirmsSameProblem = value ?? false,
                            ),
                        title: const Text('This is the same problem'),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed:
                          confirmsSameProblem &&
                                  controller.text.trim().length >= 10
                              ? () => Navigator.pop(
                                dialogContext,
                                controller.text.trim(),
                              )
                              : null,
                      child: const Text('Submit claim'),
                    ),
                  ],
                ),
          ),
    );
    controller.dispose();
    if (details == null || !mounted) return;
    setState(() => _submittingWarrantyClaim = true);
    try {
      await Supabase.instance.client.rpc<String>(
        'customer_submit_warranty_claim',
        params: {
          'p_warranty_id': warranty['id'],
          'p_details': details,
          'p_same_problem': true,
        },
      );
      if (!mounted) return;
      setState(() => _warrantyFuture = _loadWarranty());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Warranty claim submitted.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not submit claim: $error')));
    } finally {
      if (mounted) setState(() => _submittingWarrantyClaim = false);
    }
  }

  Widget _warrantySection() {
    final future = _warrantyFuture;
    if (future == null) return const SizedBox.shrink();
    return FutureBuilder<Map<String, dynamic>?>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _sectionCard('Service Warranty', [
            const Text('Could not load warranty details.'),
            TextButton(
              onPressed:
                  () => setState(() => _warrantyFuture = _loadWarranty()),
              child: const Text('Retry'),
            ),
          ]);
        }
        if (!snapshot.hasData) {
          return _sectionCard('Service Warranty', [
            const Center(child: CircularProgressIndicator()),
          ]);
        }
        final warranty = snapshot.data;
        if (warranty == null) {
          return _sectionCard('Service Warranty', [
            const Text('The service warranty is not available yet.'),
          ]);
        }
        final expiresAt =
            DateTime.tryParse(
              warranty['expires_at']?.toString() ?? '',
            )?.toLocal();
        final claim = warranty['claim'] as Map<String, dynamic>?;
        final status = warranty['status']?.toString() ?? 'Unknown';
        return _sectionCard('Service Warranty', [
          _row('Status', status),
          _row(
            'Warranty number',
            warranty['warranty_number']?.toString() ?? 'Unavailable',
          ),
          _row('Booking ID', warranty['order_id']?.toString() ?? booking.id),
          _row('Technician', booking.professionalName),
          _row(
            'Technician ID',
            booking.professionalNumber.isEmpty
                ? booking.professionalId
                : booking.professionalNumber,
          ),
          _row('Customer', booking.customerName),
          _row('Category', booking.categoryName),
          _row('Duration', '${warranty['duration_days']} days'),
          _row(
            'Work completion date',
            warranty['work_completed_at']?.toString() ??
                warranty['service_date']?.toString() ??
                'Unavailable',
          ),
          _row(
            'Expires',
            expiresAt == null
                ? 'Unavailable'
                : '${expiresAt.year}-${expiresAt.month.toString().padLeft(2, '0')}-${expiresAt.day.toString().padLeft(2, '0')}',
          ),
          _row('Service', warranty['service_details']?.toString() ?? ''),
          _row(
            'Terms',
            warranty['warranty_terms']?.toString() ?? 'No additional terms.',
          ),
          if (claim != null) ...[
            _row('Claim status', claim['status']?.toString() ?? 'pending'),
            _row('Claim details', claim['details']?.toString() ?? ''),
            if (claim['professional_visit_date'] != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF7F0),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF9BD7B5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Technician visit planned',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF17643B),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Visit date: ${claim['professional_visit_date']}',
                      style: const TextStyle(color: Color(0xFF17643B)),
                    ),
                    const SizedBox(height: 5),
                    Text(claim['professional_response']?.toString() ?? ''),
                  ],
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              const Text(
                'The technician has not sent a visit date yet.',
                style: TextStyle(color: Colors.blueGrey),
              ),
            ],
          ] else if (status == 'Active')
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed:
                    _submittingWarrantyClaim
                        ? null
                        : () => _submitWarrantyClaim(warranty),
                icon:
                    _submittingWarrantyClaim
                        ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.assignment_return_outlined),
                label: const Text('Claim warranty for same problem'),
              ),
            ),
        ]);
      },
    );
  }

  Future<List<_OrderApplication>> _loadApplications() async {
    final client = Supabase.instance.client;
    final rows = await client
        .from('order_applications')
        .select('id, professional_id, price_offer, currency_code, message')
        .eq('order_id', booking.id)
        .eq('status', 'pending')
        .order('created_at');
    final applicationRows =
        rows.map((row) => Map<String, dynamic>.from(row)).toList();
    if (applicationRows.isEmpty) return const [];

    final professionalIds =
        applicationRows
            .map((row) => row['professional_id'] as String)
            .toSet()
            .toList();
    final profiles = await client
        .from('profiles')
        .select('id, name')
        .inFilter('id', professionalIds);
    final namesById = <String, String>{
      for (final profile in profiles)
        profile['id'] as String:
            (profile['name'] as String?)?.trim().isNotEmpty == true
                ? (profile['name'] as String).trim()
                : 'Professional',
    };

    return applicationRows
        .map(
          (row) => _OrderApplication(
            id: row['id'] as String,
            professionalName:
                namesById[row['professional_id']] ?? 'Professional',
            priceOffer: (row['price_offer'] as num?)?.toDouble(),
            currencyCode: (row['currency_code'] as String? ?? 'PKR').trim(),
            message: row['message'] as String?,
          ),
        )
        .toList();
  }

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _verifyTechnician() async {
    setState(() => _checkingTechnician = true);
    try {
      final result = await Supabase.instance.client.rpc<Map<String, dynamic>>(
        'customer_verify_technician',
        params: {'p_order_id': booking.id, 'p_otp': _otpController.text.trim()},
      );
      if (!mounted) return;
      final verified = result['verified'] == true;
      setState(() => _technicianVerified = verified);
      if (verified) await _refreshCompletionState();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message']?.toString() ?? 'Verification failed.',
          ),
          backgroundColor: verified ? Colors.green : Colors.red,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not verify technician: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _checkingTechnician = false);
    }
  }

  Future<void> _refreshCompletionState() async {
    try {
      final row =
          await Supabase.instance.client
              .from('orders')
              .select(
                'service_started_at, arrived_at, work_completion_submitted_at, customer_confirmed_at, completion_issue_report_id, status, workflow_status, warranty_duration_days',
              )
              .eq('id', booking.id)
              .maybeSingle();
      var legacyApproved = false;
      try {
        legacyApproved = await Supabase.instance.client.rpc<bool>(
          'customer_has_legacy_completion_approval',
          params: {'p_order_id': booking.id},
        );
      } catch (_) {
        // The completion RPC remains authoritative if eligibility cannot load.
      }
      if (!mounted || row == null) return;
      setState(() {
        _technicianVerified = row['service_started_at'] != null;
        _technicianArrived = row['arrived_at'] != null;
        _completionIssueReported = row['completion_issue_report_id'] != null;
        _currentStatus =
            row['workflow_status']?.toString() ??
            row['status']?.toString() ??
            _currentStatus;
        _warrantyDurationDays =
            (row['warranty_duration_days'] as num?)?.toInt();
        _legacyCompletionApproved = legacyApproved;
      });
    } catch (_) {
      // Keep the last confirmed values; the RPC rechecks all state server-side.
    }
  }

  Future<void> _reportWrongTechnician() async {
    final controller = TextEditingController();
    final details = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Report wrong technician'),
            content: TextField(
              controller: controller,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Describe the identity concern',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Submit report'),
              ),
            ],
          ),
    );
    controller.dispose();
    if (details == null || details.length < 5 || !mounted) return;
    setState(() => _checkingTechnician = true);
    try {
      await Supabase.instance.client.rpc<String>(
        'customer_report_wrong_technician',
        params: {'p_order_id': booking.id, 'p_details': details},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your report was submitted.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not submit report: $error')),
      );
    } finally {
      if (mounted) setState(() => _checkingTechnician = false);
    }
  }

  Future<void> _acceptApplication(_OrderApplication application) async {
    if (_acceptingApplicationId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Accept professional'),
            content: Text(
              'Accept ${application.professionalName} for this request?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Not now'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Accept'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _acceptingApplicationId = application.id);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError(
          'Enable location services to accept this application.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError(
          'Allow location access to confirm the service address.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      await Supabase.instance.client.rpc(
        'accept_order_application',
        params: {
          'p_order_id': booking.id,
          'p_application_id': application.id,
          'p_client_location': {
            'address': booking.address,
            'lat': position.latitude,
            'lng': position.longitude,
          },
        },
      );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Professional accepted.')));
      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not accept application: ${error.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not accept application: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _acceptingApplicationId = null);
    }
  }

  Widget _applicationOffers() {
    final future = _applicationsFuture;
    if (future == null) return const SizedBox.shrink();

    return FutureBuilder<List<_OrderApplication>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _sectionCard('Professional Applications', [
            Text(
              'Could not load applications: ${snapshot.error}',
              style: const TextStyle(color: Colors.red),
            ),
            TextButton(
              onPressed:
                  () =>
                      setState(() => _applicationsFuture = _loadApplications()),
              child: const Text('Retry'),
            ),
          ]);
        }
        if (!snapshot.hasData) {
          return _sectionCard('Professional Applications', [
            const Center(child: CircularProgressIndicator()),
          ]);
        }

        final applications = snapshot.data!;
        if (applications.isEmpty) {
          return _sectionCard('Professional Applications', [
            const Text('No professionals have applied yet.'),
          ]);
        }

        return _sectionCard(
          'Professional Applications',
          applications
              .map(
                (application) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7FAFF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFDCEAFF)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          application.professionalName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(application.priceLabel),
                        if (application.message?.trim().isNotEmpty == true) ...[
                          const SizedBox(height: 4),
                          Text(application.message!.trim()),
                        ],
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed:
                                _acceptingApplicationId == null
                                    ? () => _acceptApplication(application)
                                    : null,
                            child:
                                _acceptingApplicationId == application.id
                                    ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                    : const Text('Accept professional'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Future<void> _cancelBooking() async {
    if (!booking.canCancel || _isCancelling || _isConfirmingCancellation) {
      return;
    }

    setState(() => _isConfirmingCancellation = true);
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: const Text('Cancel Booking'),
              content: const Text(
                'Are you sure you want to cancel this booking?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('No'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text(
                    'Yes, Cancel',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
      );
    } finally {
      if (mounted) setState(() => _isConfirmingCancellation = false);
    }
    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      await Supabase.instance.client.rpc(
        'customer_cancel_order',
        params: {'p_order_id': booking.id},
      );
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Booking cancelled.')));
      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not cancel booking: ${error.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not cancel booking: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  Future<void> _completeBooking() async {
    final isLegacy = _legacyCompletionApproved && _currentStatus == 'assigned';
    if ((!isLegacy && _currentStatus != 'awaiting_customer_confirmation') ||
        (isLegacy &&
            !booking.canCompleteWithState(
              technicianVerified: _technicianVerified,
              warrantySelected: _warrantyDurationDays != null,
              legacyApproval: _legacyCompletionApproved,
            )) ||
        _isCompleting ||
        _isConfirmingCompletion) {
      return;
    }

    setState(() => _isConfirmingCompletion = true);
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: const Text('Confirm Work Completed'),
              content: Text(
                isLegacy
                    ? 'Confirm this previously serviced order as completed. No warranty will be created for legacy work.'
                    : 'Technician has completed your work. Have you checked the service?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Not Yet'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(
                    isLegacy
                        ? 'Confirm Legacy Completion'
                        : 'Done – Confirm Work Completed',
                  ),
                ),
              ],
            ),
      );
    } finally {
      if (mounted) setState(() => _isConfirmingCompletion = false);
    }
    if (confirmed != true || !mounted) return;

    setState(() => _isCompleting = true);
    try {
      await Supabase.instance.client.rpc(
        isLegacy ? 'complete_order' : 'customer_confirm_work_completion',
        params: {'p_order_id': booking.id},
      );
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Work confirmed. Booking completed.')),
      );
      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not complete booking: ${error.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not complete booking: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isCompleting = false);
    }
  }

  Future<void> _reportCompletionIssue() async {
    final controller = TextEditingController();
    final details = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: const Text('Report a service issue'),
                  content: TextField(
                    controller: controller,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 2000,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'What needs attention?',
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed:
                          controller.text.trim().length >= 5
                              ? () => Navigator.pop(
                                dialogContext,
                                controller.text.trim(),
                              )
                              : null,
                      child: const Text('Submit issue'),
                    ),
                  ],
                ),
          ),
    );
    controller.dispose();
    if (details == null || !mounted) return;
    setState(() => _checkingTechnician = true);
    try {
      await Supabase.instance.client.rpc<String>(
        'customer_report_completion_issue',
        params: {'p_order_id': booking.id, 'p_details': details},
      );
      await _refreshCompletionState();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Issue sent to support. Booking remains awaiting confirmation.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not submit issue: $error')));
    } finally {
      if (mounted) setState(() => _checkingTechnician = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FF),
      appBar: AppBar(
        title: const Text('Booking Details'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Status banner + visual progress stepper
                  ServoCard(
                    padding: const EdgeInsets.all(18),
                    radius: 20,
                    borderColor: booking.statusColor.withValues(alpha: 0.35),
                    shadowColor: booking.statusColor,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: booking.statusColor.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                Icons.event_note_rounded,
                                color: booking.statusColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Booking Status',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: ServoColors.textMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _currentStatusLabel,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: booking.statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (_currentStatus != 'cancelled') ...[
                          const SizedBox(height: 16),
                          ServoWorkflowStepper(
                            steps: const ['Booked', 'PIN', 'Arrived', 'Done'],
                            currentStep: switch (_currentStatus) {
                              'completed' => 4,
                              'awaiting_customer_confirmation' => 3,
                              'arrived' => 2,
                              'arrival_pin_verified' => 2,
                              'assigned' => _technicianVerified ? 2 : 1,
                              _ => 0,
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _sectionCard('Technician Info', [
                    _row('Name', booking.professionalName),
                    _row('Category', booking.categoryName),
                    _row(
                      'Warranty term',
                      _warrantyDurationDays == null
                          ? 'Technician has not selected one yet'
                          : '$_warrantyDurationDays days',
                    ),
                    if (_currentStatus == 'assigned' &&
                        !_technicianVerified) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Verify the technician before allowing service to start.',
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        decoration: const InputDecoration(
                          labelText: '6-digit arrival code',
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed:
                              _checkingTechnician ? null : _verifyTechnician,
                          child:
                              _checkingTechnician
                                  ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                  : const Text('Verify Technician'),
                        ),
                      ),
                      TextButton.icon(
                        onPressed:
                            _checkingTechnician ? null : _reportWrongTechnician,
                        icon: const Icon(Icons.report_gmailerrorred_outlined),
                        label: const Text('Report wrong technician'),
                      ),
                    ] else if (_currentStatus == 'assigned' ||
                        _currentStatus == 'arrival_pin_verified' ||
                        _currentStatus == 'arrived' ||
                        _currentStatus == 'awaiting_customer_confirmation')
                      Text(
                        _currentStatus == 'arrived' || _technicianArrived
                            ? 'I Have Arrived · Arrival PIN verified'
                            : _technicianVerified
                            ? 'Arrival PIN verified. Waiting for technician arrival confirmation.'
                            : 'Technician identity verified.',
                      ),
                  ]),
                  const SizedBox(height: 12),
                  _sectionCard('Service Info', [
                    _row('Service', booking.serviceName),
                    if (booking.serviceHours != null)
                      _row('Required hours', '${booking.serviceHours} h'),
                    _row('Date', booking.serviceDate ?? 'Not scheduled'),
                    _row('Time', booking.serviceTime ?? 'Not scheduled'),
                  ]),
                  const SizedBox(height: 12),
                  _sectionCard('Location', [_row('Address', booking.address)]),
                  if (booking.orderType == 'customer_post' &&
                      (booking.status == 'waiting' ||
                          booking.status == 'pending')) ...[
                    const SizedBox(height: 12),
                    _applicationOffers(),
                  ],
                  const SizedBox(height: 12),
                  _sectionCard('Payment', [
                    _row('Estimated Cost', booking.priceLabel, bold: true),
                    _row('Payment', 'Cash on Service'),
                  ]),
                  if (booking.status == 'completed') ...[
                    const SizedBox(height: 12),
                    _warrantySection(),
                    const SizedBox(height: 12),
                    const SizedBox(height: 12),
                    OrderReviewSection(orderId: booking.id),
                  ],
                  const SizedBox(height: 20),
                  if (booking.canComplete ||
                      (_legacyCompletionApproved &&
                          _currentStatus == 'assigned'))
                    Column(
                      children: [
                        if (_currentStatus ==
                            'awaiting_customer_confirmation') ...[
                          const Text(
                            'Technician has completed your work. Have you checked the service?',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          if (_completionIssueReported)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF7E6),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFFD98A),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.report_gmailerrorred_outlined,
                                    color: Color(0xFF9A5B00),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Your issue report was received. Support will review it; this booking is still awaiting your completion confirmation.',
                                      style: TextStyle(
                                        color: Color(0xFF704300),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            OutlinedButton.icon(
                              onPressed:
                                  _checkingTechnician
                                      ? null
                                      : _reportCompletionIssue,
                              icon: const Icon(Icons.report_problem_outlined),
                              label: const Text('Report a service issue'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF9A3F35),
                                side: const BorderSide(
                                  color: Color(0xFFE5AAA4),
                                ),
                              ),
                            ),
                        ],
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed:
                                _isCompleting || _isConfirmingCompletion
                                    ? null
                                    : _completeBooking,
                            icon:
                                _isCompleting
                                    ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                    : const Icon(Icons.check_circle_outline),
                            label: Text(
                              _isCompleting
                                  ? 'Confirming...'
                                  : _currentStatus ==
                                      'awaiting_customer_confirmation'
                                  ? 'Done – Confirm Work Completed'
                                  : 'Confirm Legacy Completion',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1769E8),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (booking.canCancel)
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed:
                            _isCancelling || _isConfirmingCancellation
                                ? null
                                : _cancelBooking,
                        icon:
                            _isCancelling
                                ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                                : const Icon(
                                  Icons.cancel_outlined,
                                  color: Colors.red,
                                ),
                        label: Text(
                          _isCancelling ? 'Cancelling...' : 'Cancel Booking',
                          style: const TextStyle(color: Colors.red),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionCard(String title, List<Widget> rows) {
    return ServoCard(
      padding: const EdgeInsets.all(18),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: ServoColors.navy,
            ),
          ),
          const SizedBox(height: 12),
          ...rows,
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: ServoColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                color: ServoColors.navy,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderApplication {
  final String id;
  final String professionalName;
  final double? priceOffer;
  final String currencyCode;
  final String? message;

  const _OrderApplication({
    required this.id,
    required this.professionalName,
    required this.priceOffer,
    required this.currencyCode,
    required this.message,
  });

  String get priceLabel {
    if (priceOffer == null) return 'Price on request';
    final amount =
        priceOffer == priceOffer!.roundToDouble()
            ? priceOffer!.toStringAsFixed(0)
            : priceOffer!.toStringAsFixed(2);
    return '${currencyCode.isEmpty ? 'PKR' : currencyCode} $amount';
  }
}
