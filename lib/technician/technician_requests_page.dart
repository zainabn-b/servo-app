import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../ui/servo_theme.dart';
import 'technician_order.dart';
import 'technician_repository.dart';
import 'technician_warranty_claims_page.dart';

class TechnicianRequestsPage extends StatefulWidget {
  final String name;
  final String professionalId;

  const TechnicianRequestsPage({
    super.key,
    required this.name,
    required this.professionalId,
  });

  @override
  State<TechnicianRequestsPage> createState() => TechnicianRequestsPageState();
}

class TechnicianRequestsPageState extends State<TechnicianRequestsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _repository = TechnicianRepository();
  List<TechnicianOrder> _orders = [];
  final Set<String> _applyingOrderIds = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _loadOrders();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await _repository.fetchRequests(widget.professionalId);
      if (!mounted) return;
      setState(() {
        _orders = orders;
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

  Future<void> reload() => _loadOrders();

  Future<void> _apply(TechnicianOrder order) async {
    if (_applyingOrderIds.contains(order.id)) return;
    setState(() => _applyingOrderIds.add(order.id));
    try {
      await _repository.applyToOrder(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Application submitted'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadOrders();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not submit application: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _applyingOrderIds.remove(order.id));
    }
  }

  List<TechnicianOrder> _filter(int tab) {
    switch (tab) {
      case 1:
        return _orders
            .where(
              (order) =>
                  order.hasApplication &&
                  order.orderStatus != 'assigned' &&
                  order.orderStatus != 'awaiting_customer_confirmation' &&
                  order.orderStatus != 'completed' &&
                  order.orderStatus != 'cancelled',
            )
            .toList();
      case 2:
        return _orders
            .where(
              (order) =>
                  order.professionalId == widget.professionalId &&
                  (order.orderStatus == 'assigned' ||
                      order.orderStatus == 'awaiting_customer_confirmation'),
            )
            .toList();
      case 3:
        return _orders
            .where((order) => order.belongsToHistoryFor(widget.professionalId))
            .toList();
      default:
        return _orders.where((order) => order.isAvailableToApply).toList();
    }
  }

  String _emptyMessage(int tab) {
    switch (tab) {
      case 1:
        return 'You have no applications on open customer-post requests. Direct bookings appear under Assigned.';
      case 2:
        return 'You have no assigned jobs.';
      case 3:
        return 'No completed or cancelled jobs yet. Work awaiting customer confirmation stays under Assigned.';
      default:
        return 'No open customer-post requests are available. Direct bookings appear under Assigned.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              22,
              MediaQuery.paddingOf(context).top + 16,
              14,
              22,
            ),
            decoration: const BoxDecoration(
              gradient: ServoColors.heroGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Service Requests',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Your bookings and past jobs',
                        style: TextStyle(
                          color: Color(0xFFDCEAFF),
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Warranty claims',
                  onPressed:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => TechnicianWarrantyClaimsPage(
                                professionalId: widget.professionalId,
                              ),
                        ),
                      ),
                  icon: const Icon(
                    Icons.verified_user_outlined,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  onPressed: _loading ? null : _loadOrders,
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                  tooltip: 'Refresh requests',
                ),
              ],
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: ServoColors.border),
                ),
                child: TabBar(
                  controller: _tabCtrl,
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
                    fontSize: 12,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: const [
                    Tab(text: 'Available', height: 36),
                    Tab(text: 'My Applications', height: 36),
                    Tab(text: 'Assigned', height: 36),
                    Tab(text: 'History', height: 36),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorState(message: _error!, onRetry: _loadOrders)
              : TabBarView(
                controller: _tabCtrl,
                children: List.generate(4, (index) {
                  final orders = _filter(index);
                  if (orders.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: _loadOrders,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          Padding(padding: const EdgeInsets.fromLTRB(22, 12, 22, 0), child: Text(_tabCountLabel(index, 0), style: const TextStyle(color: Color(0xFF555F70), fontWeight: FontWeight.w700))),
                          SizedBox(height: MediaQuery.sizeOf(context).height * 0.20),
                          Center(
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.inbox,
                                  size: 60,
                                  color: Colors.grey,
                                ),
                                const SizedBox(height: 12),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                  ),
                                  child: Text(
                                    _emptyMessage(index),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: _loadOrders,
                    child: Column(children: [
                      Padding(padding: const EdgeInsets.fromLTRB(22, 8, 22, 2), child: Align(alignment: Alignment.centerLeft, child: Text(_tabCountLabel(index, orders.length), style: const TextStyle(color: Color(0xFF555F70), fontWeight: FontWeight.w700)))),
                      Expanded(child: ListView.builder(
                        padding: const EdgeInsets.only(top: 4, bottom: 22),
                        itemCount: orders.length,
                        itemBuilder: (context, itemIndex) => _RequestCard(
                          order: orders[itemIndex],
                          professionalId: widget.professionalId,
                          onApply: () => _apply(orders[itemIndex]),
                          isApplying: _applyingOrderIds.contains(orders[itemIndex].id),
                          onRefresh: _loadOrders,
                        ),
                      )),
                    ]),
                  );
                }),
              ),
          ),
        ],
      ),
    );
  }

  String _tabCountLabel(int tab, int count) {
    final noun = switch (tab) { 0 => 'available request', 1 => 'application', 2 => 'assigned job', _ => 'completed or cancelled job' };
    return '$count $noun${count == 1 ? '' : 's'}';
  }
}

class _RequestCard extends StatelessWidget {
  final TechnicianOrder order;
  final String professionalId;
  final VoidCallback onApply;
  final bool isApplying;
  final Future<void> Function() onRefresh;

  const _RequestCard({
    required this.order,
    required this.professionalId,
    required this.onApply,
    required this.isApplying,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => RequestDetailPage(
                    order: order,
                    professionalId: professionalId,
                    onRefresh: onRefresh,
                  ),
            ),
          ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: order.statusColor.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1769E8).withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.person,
                        color: Color(0xFF1769E8),
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          order.customerName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _StatusBadge(order: order),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${order.service} · ${order.category}',
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
            if (order.applicationStatus != null) ...[
              const SizedBox(height: 6),
              _ApplicationStatus(order: order),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 13, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  '${order.date} at ${order.time}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 13,
                  color: Colors.grey,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    order.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
              ],
            ),
            if (order.canApply) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isApplying ? null : onApply,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1769E8),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  child:
                      isApplying
                          ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                          : Text(
                            order.applicationStatus == 'cancelled'
                                ? 'Apply Again'
                                : 'Apply',
                          ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class RequestDetailPage extends StatefulWidget {
  final TechnicianOrder order;
  final String professionalId;
  final Future<void> Function() onRefresh;

  const RequestDetailPage({
    super.key,
    required this.order,
    required this.professionalId,
    required this.onRefresh,
  });

  @override
  State<RequestDetailPage> createState() => _RequestDetailPageState();
}

class _RequestDetailPageState extends State<RequestDetailPage> {
  final _repository = TechnicianRepository();
  bool _working = false;
  bool _arrivalCodeIssued = false;
  String? _arrivalOtp;
  int? _selectedWarrantyDays;
  bool _serviceVerified = false;
  bool _hasArrived = false;
  bool _completionSubmitted = false;
  bool _warrantyGenerated = false;
  String? _warrantyNumber;
  Map<String, dynamic>? _warrantyInfo;
  String _professionalName = 'Technician';
  String _professionalNumber = '';
  DateTime? _completionSubmittedAt;
  final _warrantyTermsController = TextEditingController(
    text:
        'Warranty covers the listed service work only. Damage from misuse, external causes, or unrelated faults is excluded.',
  );
  String _currentStatus = '';
  String get _currentStatusLabel => switch (_currentStatus) {
    'arrival_pin_verified' => 'Arrival PIN Verified',
    'arrived' => 'I Have Arrived',
    'awaiting_customer_confirmation' =>
      'Work Completed – Awaiting Customer Confirmation',
    'completed' => 'Completed',
    'assigned' => 'Assigned',
    _ => _titleCase(_currentStatus),
  };

  @override
  void initState() {
    super.initState();
    _selectedWarrantyDays = widget.order.warrantyDurationDays ?? 15;
    _serviceVerified = widget.order.serviceStartedAt != null;
    _hasArrived = widget.order.arrivedAt != null;
    _completionSubmitted = widget.order.workCompletionSubmittedAt != null;
    _currentStatus = widget.order.workflowStatus;
    _refreshLifecycle();
    _loadProfessionalIdentity();
  }

  @override
  void dispose() {
    _warrantyTermsController.dispose();
    super.dispose();
  }

  Future<void> _loadProfessionalIdentity() async {
    try {
      final profile =
          await Supabase.instance.client
              .from('profiles')
              .select('name')
              .eq('id', widget.professionalId)
              .maybeSingle();
      final professional =
          await Supabase.instance.client
              .from('professionals')
              .select('professional_number')
              .eq('profile_id', widget.professionalId)
              .maybeSingle();
      if (!mounted) return;
      setState(() {
        _professionalName =
            profile?['name']?.toString().trim().isNotEmpty == true
                ? profile!['name'].toString().trim()
                : 'Technician';
        _professionalNumber =
            professional?['professional_number']?.toString() ?? '';
      });
    } catch (_) {}
  }

  Future<void> _refreshLifecycle() async {
    try {
      final row =
          await Supabase.instance.client
              .from('orders')
              .select(
                'status,workflow_status,service_started_at,arrived_at,work_completion_submitted_at,warranty_duration_days',
              )
              .eq('id', widget.order.id)
              .maybeSingle();
      final warranty =
          await Supabase.instance.client
              .from('service_warranties_with_status')
              .select(
                'id,warranty_number,warranty_terms,duration_days,service_date,expires_at,work_completed_at,status',
              )
              .eq('order_id', widget.order.id)
              .maybeSingle();
      if (!mounted || row == null) return;
      setState(() {
        _currentStatus =
            row['workflow_status']?.toString() ??
            row['status']?.toString() ??
            _currentStatus;
        _serviceVerified = row['service_started_at'] != null;
        _hasArrived = row['arrived_at'] != null;
        _completionSubmitted = row['work_completion_submitted_at'] != null;
        _completionSubmittedAt = DateTime.tryParse(
          row['work_completion_submitted_at']?.toString() ?? '',
        );
        _selectedWarrantyDays =
            (row['warranty_duration_days'] as num?)?.toInt() ??
            _selectedWarrantyDays;
        _warrantyGenerated = warranty != null;
        _warrantyInfo =
            warranty == null ? null : Map<String, dynamic>.from(warranty);
        _warrantyNumber = warranty?['warranty_number']?.toString();
        if (warranty?['warranty_terms'] != null) {
          _warrantyTermsController.text =
              warranty!['warranty_terms'].toString();
        }
      });
    } catch (_) {
      // The server RPCs remain authoritative; keep cached progress if refresh is unavailable.
    }
  }

  Future<void> _generateWarranty() async {
    final days = _selectedWarrantyDays ?? 15;
    if (_working) return;
    setState(() => _working = true);
    try {
      final number = await Supabase.instance.client.rpc<String>(
        'professional_generate_warranty',
        params: {
          'p_order_id': widget.order.id,
          'p_duration_days': days,
          'p_terms': _warrantyTermsController.text.trim(),
        },
      );
      if (!mounted) return;
      setState(() {
        _working = false;
        _warrantyGenerated = true;
        _warrantyNumber = number;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$days-day warranty $number generated.')),
      );
      await widget.onRefresh();
      await _refreshLifecycle();
    } catch (error) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save warranty: $error')),
      );
    }
  }

  Future<void> _requestArrivalCode() async {
    setState(() => _working = true);
    try {
      final otp = await Supabase.instance.client.rpc<String>(
        'technician_mark_arrived',
        params: {'p_order_id': widget.order.id},
      );
      if (!mounted) return;
      setState(() {
        _working = false;
        _arrivalCodeIssued = true;
        _arrivalOtp = otp;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Show the one-time code to the customer for verification.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not mark arrival: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _markArrived() async {
    setState(() => _working = true);
    try {
      await Supabase.instance.client.rpc(
        'technician_confirm_arrived',
        params: {'p_order_id': widget.order.id},
      );
      if (!mounted) return;
      setState(() {
        _working = false;
        _hasArrived = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Arrival recorded and customer notified.'),
        ),
      );
      await widget.onRefresh();
    } catch (error) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not confirm arrival: $error')),
      );
    }
  }

  Future<void> _submitWorkCompletion() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await Supabase.instance.client.rpc(
        'professional_submit_work_completion',
        params: {'p_order_id': widget.order.id},
      );
      if (!mounted) return;
      setState(() {
        _working = false;
        _completionSubmitted = true;
        _currentStatus = 'awaiting_customer_confirmation';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Work submitted for customer confirmation.'),
        ),
      );
      await widget.onRefresh();
    } catch (error) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not submit completion: $error')),
      );
    }
  }

  Future<void> _perform(
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _working = true);
    try {
      await action();
      await widget.onRefresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage), backgroundColor: Colors.green),
      );
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Request failed: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _cancelAssignedOrder() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Cancel assigned order?'),
            content: const Text(
              'This cancels the assigned order and closes its applications.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep Order'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Cancel Order'),
              ),
            ],
          ),
    );
    if (confirmed == true) {
      await _perform(
        () => _repository.cancelAssignedOrder(widget.order.id),
        'Assigned order cancelled',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FF),
      appBar: AppBar(
        title: const Text('Request Details'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  ServoCard(
                    padding: const EdgeInsets.all(18),
                    radius: 20,
                    borderColor: order.statusColor.withValues(alpha: 0.35),
                    shadowColor: order.statusColor,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: order.statusColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                Icons.assignment_turned_in_rounded,
                                color: order.statusColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Request Status',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: ServoColors.textMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    order.statusLabel,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: order.statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (order.professionalId == widget.professionalId &&
                            _currentStatus != 'cancelled') ...[
                          const SizedBox(height: 16),
                          ServoWorkflowStepper(
                            steps: const ['Assigned', 'PIN', 'Arrived', 'Done'],
                            currentStep: switch (_currentStatus) {
                              'completed' => 4,
                              'awaiting_customer_confirmation' => 3,
                              'arrived' => 2,
                              'arrival_pin_verified' => 2,
                              'assigned' => _serviceVerified ? 2 : 1,
                              _ => 0,
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _section('Customer', [
                    _row('Name', order.customerName),
                    _row(
                      'Phone',
                      order.customerPhone.isEmpty
                          ? 'Not provided'
                          : order.customerPhone,
                    ),
                  ]),
                  const SizedBox(height: 10),
                  _section('Service', [
                    _row('Service', order.service),
                    _row('Category', order.category),
                    _row('Date', order.date),
                    _row('Time', order.time),
                    if (order.description?.isNotEmpty == true)
                      _row('Description', order.description!),
                  ]),
                  const SizedBox(height: 10),
                  _OrderAttachmentsView(orderId: order.id),
                  const SizedBox(height: 10),
                  _section('Location', [_row('Address', order.address)]),
                  const SizedBox(height: 10),
                  _section('Payment', [
                    _row(
                      'Customer offer',
                      _formatPrice(order.priceOffer, order.currencyCode),
                    ),
                    if (order.applicationPriceOffer != null)
                      _row(
                        'Your offer',
                        _formatPrice(
                          order.applicationPriceOffer,
                          order.currencyCode,
                        ),
                      ),
                    _row(
                      'Application',
                      order.applicationStatus == null
                          ? 'Not submitted'
                          : _titleCase(order.applicationStatus!),
                    ),
                    _row('Order', _currentStatusLabel),
                  ]),
                  if (order.professionalId == widget.professionalId &&
                      (_currentStatus == 'assigned' ||
                          _currentStatus == 'arrival_pin_verified' ||
                          _currentStatus == 'arrived' ||
                          _currentStatus ==
                              'awaiting_customer_confirmation')) ...[
                    if (_arrivalOtp != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCEAFF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'Show this arrival code to your customer',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 6),
                            SelectableText(
                              _arrivalOtp!,
                              style: const TextStyle(
                                fontSize: 30,
                                letterSpacing: 8,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF142B55),
                              ),
                            ),
                            const Text(
                              'Expires in 10 minutes. Do not send it through chat.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _section('Booking progress', [
                      Text(
                        _completionSubmitted
                            ? 'Work Completed – Awaiting Customer Confirmation'
                            : _hasArrived
                            ? 'I Have Arrived'
                            : _serviceVerified
                            ? 'Arrival PIN Verified'
                            : 'Waiting for customer to verify the arrival PIN',
                      ),
                      TextButton.icon(
                        onPressed: _working ? null : _refreshLifecycle,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Refresh booking status'),
                      ),
                    ]),
                  ],
                  const SizedBox(height: 20),
                  if (order.canApply)
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed:
                            _working
                                ? null
                                : () => _perform(
                                  () => _repository.applyToOrder(order.id),
                                  'Application submitted',
                                ),
                        icon:
                            _working
                                ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                : const Icon(Icons.send, color: Colors.white),
                        label: Text(
                          order.applicationStatus == 'cancelled'
                              ? 'Apply Again'
                              : 'Apply for this Job',
                          style: const TextStyle(color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1769E8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    )
                  else if (order.professionalId == widget.professionalId &&
                      (_currentStatus == 'assigned' ||
                          _currentStatus == 'arrival_pin_verified' ||
                          _currentStatus == 'arrived' ||
                          _currentStatus == 'awaiting_customer_confirmation'))
                    Column(
                      children: [
                        if (!_serviceVerified && _currentStatus == 'assigned')
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed:
                                  _working || _arrivalCodeIssued
                                      ? null
                                      : _requestArrivalCode,
                              icon:
                                  _working
                                      ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                      : const Icon(Icons.pin_outlined),
                              label: Text(
                                _arrivalCodeIssued
                                    ? 'Arrival PIN sent'
                                    : 'Request Arrival PIN',
                              ),
                            ),
                          ),
                        if (_serviceVerified &&
                            !_hasArrived &&
                            _currentStatus == 'arrival_pin_verified')
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed: _working ? null : _markArrived,
                              icon: const Icon(Icons.location_on_outlined),
                              label: const Text('I Have Arrived'),
                            ),
                          ),
                        if (_hasArrived &&
                            !_completionSubmitted &&
                            _currentStatus == 'arrived')
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed:
                                  _working ? null : _submitWorkCompletion,
                              icon: const Icon(Icons.task_alt),
                              label: const Text(
                                'Work Completed – Submit for Customer Confirmation',
                              ),
                            ),
                          ),
                        if (_completionSubmitted) ...[
                          _section('Digital service warranty', [
                            if (_warrantyGenerated)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _row(
                                    'Warranty number',
                                    _warrantyNumber ??
                                        _warrantyInfo?['warranty_number']
                                            ?.toString() ??
                                        'Saved',
                                  ),
                                  _row(
                                    'Status',
                                    _warrantyInfo?['status']?.toString() ??
                                        'Active',
                                  ),
                                  _row(
                                    'Duration',
                                    '${_warrantyInfo?['duration_days'] ?? _selectedWarrantyDays} days',
                                  ),
                                  _row(
                                    'Work completion date',
                                    _warrantyInfo?['work_completed_at']
                                            ?.toString() ??
                                        _completionSubmittedAt
                                            ?.toLocal()
                                            .toString() ??
                                        'Unavailable',
                                  ),
                                  _row(
                                    'Warranty start date',
                                    _warrantyInfo?['service_date']
                                            ?.toString() ??
                                        'Unavailable',
                                  ),
                                  _row(
                                    'Expiry',
                                    _warrantyInfo?['expires_at']?.toString() ??
                                        'Unavailable',
                                  ),
                                  _row(
                                    'Terms',
                                    _warrantyInfo?['warranty_terms']
                                            ?.toString() ??
                                        _warrantyTermsController.text,
                                  ),
                                ],
                              )
                            else ...[
                              const Text(
                                'Review these booking details and issue a warranty for this completed service.',
                              ),
                              _row('Customer', order.customerName),
                              _row('Technician', _professionalName),
                              _row(
                                'Technician ID',
                                _professionalNumber.isEmpty
                                    ? widget.professionalId
                                    : _professionalNumber,
                              ),
                              _row('Booking ID', order.id),
                              _row('Service category', order.category),
                              _row(
                                'Service description',
                                order.description?.trim().isNotEmpty == true
                                    ? order.description!.trim()
                                    : order.service,
                              ),
                              _row(
                                'Work completion date',
                                _completionSubmittedAt?.toLocal().toString() ??
                                    'Recorded when completion is submitted',
                              ),
                              const SizedBox(height: 8),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<int>(
                                initialValue: _selectedWarrantyDays,
                                decoration: const InputDecoration(
                                  labelText: 'Warranty duration',
                                ),
                                items:
                                    const [7, 15, 30]
                                        .map(
                                          (days) => DropdownMenuItem(
                                            value: days,
                                            child: Text('$days days'),
                                          ),
                                        )
                                        .toList(),
                                onChanged:
                                    _working
                                        ? null
                                        : (days) => setState(
                                          () => _selectedWarrantyDays = days,
                                        ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _warrantyTermsController,
                                minLines: 2,
                                maxLines: 5,
                                maxLength: 2000,
                                enabled: !_working,
                                decoration: const InputDecoration(
                                  labelText: 'Warranty terms and conditions',
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed:
                                      _working ? null : _generateWarranty,
                                  icon: const Icon(Icons.verified_outlined),
                                  label: const Text('Generate Warranty'),
                                ),
                              ),
                            ],
                          ]),
                        ],
                        const SizedBox(height: 10),
                        if (_currentStatus == 'assigned')
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: _working ? null : _cancelAssignedOrder,
                              icon: const Icon(Icons.cancel_outlined),
                              label: const Text('Cancel Assigned Order'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                                side: const BorderSide(color: Colors.red),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                      ],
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

  Widget _section(String title, List<Widget> rows) {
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
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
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
              style: const TextStyle(
                fontSize: 13.5,
                color: ServoColors.navy,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderAttachmentsView extends StatefulWidget {
  final String orderId;
  const _OrderAttachmentsView({required this.orderId});

  @override
  State<_OrderAttachmentsView> createState() => _OrderAttachmentsViewState();
}

class _OrderAttachmentsViewState extends State<_OrderAttachmentsView> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final rows = await client
        .from('order_attachments')
        .select('attachment_kind, object_path, content_type, byte_size')
        .eq('order_id', widget.orderId)
        .order('created_at');
    final attachments = <Map<String, dynamic>>[];
    for (final row in rows) {
      final attachment = Map<String, dynamic>.from(row);
      attachment['signed_url'] = await client.storage
          .from('servo-order-attachments')
          .createSignedUrl(row['object_path'] as String, 900);
      attachments.add(attachment);
    }
    return attachments;
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _attachmentCard([
              const Text('Could not load problem attachments.'),
              TextButton.icon(
                onPressed: () => setState(() => _future = _load()),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ]);
          }
          if (!snapshot.hasData) {
            return _attachmentCard([
              const Center(child: CircularProgressIndicator()),
            ]);
          }
          final attachments = snapshot.data!;
          if (attachments.isEmpty) {
            return _attachmentCard([
              const Text('No photos or voice notes attached.'),
            ]);
          }
          return _attachmentCard(
            attachments.map((attachment) {
              final url = attachment['signed_url'] as String;
              if (attachment['attachment_kind'] == 'image') {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Image.network(
                    url,
                    height: 190,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    loadingBuilder:
                        (context, child, progress) =>
                            progress == null
                                ? child
                                : const SizedBox(
                                  height: 120,
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                    errorBuilder:
                        (_, __, ___) => const Text('Could not load image.'),
                  ),
                );
              }
              return _VoiceAttachmentPlayer(url: url);
            }).toList(),
          );
        },
      );

  Widget _attachmentCard(List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF1769E8).withValues(alpha: 0.06),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Problem attachments',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF142B55),
          ),
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

class _VoiceAttachmentPlayer extends StatefulWidget {
  final String url;
  const _VoiceAttachmentPlayer({required this.url});

  @override
  State<_VoiceAttachmentPlayer> createState() => _VoiceAttachmentPlayerState();
}

class _VoiceAttachmentPlayerState extends State<_VoiceAttachmentPlayer> {
  late final VideoPlayerController _controller;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller
        .initialize()
        .then((_) {
          if (mounted) setState(() {});
        })
        .catchError((Object error) {
          if (mounted) setState(() => _error = error);
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return const ListTile(title: Text('Could not play voice note.'));
    }
    if (!_controller.value.isInitialized) {
      return const ListTile(
        leading: SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        title: Text('Loading voice note…'),
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: IconButton(
        onPressed: () async {
          if (_controller.value.isPlaying) {
            await _controller.pause();
          } else {
            await _controller.play();
          }
          if (mounted) setState(() {});
        },
        icon: Icon(
          _controller.value.isPlaying ? Icons.pause_circle : Icons.play_circle,
          color: const Color(0xFF1769E8),
          size: 34,
        ),
      ),
      title: const Text('Customer voice description'),
      subtitle: Text(_controller.value.isPlaying ? 'Playing' : 'Tap to play'),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final TechnicianOrder order;

  const _StatusBadge({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: order.statusColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        order.statusLabel,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: order.statusColor,
        ),
      ),
    );
  }
}

class _ApplicationStatus extends StatelessWidget {
  final TechnicianOrder order;

  const _ApplicationStatus({required this.order});

  @override
  Widget build(BuildContext context) {
    final status = order.applicationStatus!;
    final color = switch (status) {
      'pending' => Colors.orange,
      'accepted' => Colors.green,
      'cancelled' || 'rejected' => Colors.red,
      _ => Colors.blueGrey,
    };
    final label = switch (status) {
      'pending' => 'Application: Pending',
      'accepted' => 'Application: Accepted',
      'cancelled' => 'Application: Cancelled',
      'rejected' => 'Application: Rejected',
      _ => 'Application: $status',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            const Text(
              'Could not load requests',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatPrice(double? price, String currency) {
  if (price == null) return 'Not provided';
  return '$currency ${price.toStringAsFixed(2)}';
}

String _titleCase(String value) => value
    .split('_')
    .map(
      (part) =>
          part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}',
    )
    .join(' ');
