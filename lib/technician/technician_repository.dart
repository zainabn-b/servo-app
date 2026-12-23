import 'package:supabase_flutter/supabase_flutter.dart';

import '../account_id.dart';
import 'technician_order.dart';

class TechnicianProfileData {
  final String name;
  final String technicianId;
  final String phone;
  final String specialty;
  final String badgeStatus;
  final String serviceRates;
  final String averageRating;
  final int reviewCount;
  final int completedJobs;
  final String approvalStatus;
  final String approvalRejectionReason;
  final String availabilityStatus;
  final String city;
  final String area;
  final int? experienceYears;
  final List<String> skills;

  const TechnicianProfileData({
    required this.name,
    required this.technicianId,
    required this.phone,
    required this.specialty,
    required this.badgeStatus,
    required this.serviceRates,
    required this.averageRating,
    required this.reviewCount,
    required this.completedJobs,
    required this.approvalStatus,
    required this.approvalRejectionReason,
    required this.availabilityStatus,
    required this.city,
    required this.area,
    required this.experienceYears,
    required this.skills,
  });
}

class TechnicianDashboardData {
  final List<TechnicianOrder> recentOrders;
  final int pendingApplications;
  final int assignedOrders;
  final int completedOrders;
  final int pendingWarrantyClaims;

  const TechnicianDashboardData({
    required this.recentOrders,
    required this.pendingApplications,
    required this.assignedOrders,
    required this.completedOrders,
    required this.pendingWarrantyClaims,
  });
}

class TechnicianWarrantyClaim {
  final String id;
  final String orderId;
  final String warrantyNumber;
  final String customerName;
  final String customerPhone;
  final String serviceDetails;
  final String issueDetails;
  final String status;
  final int durationDays;
  final DateTime createdAt;
  final DateTime expiresAt;
  final DateTime? professionalVisitDate;
  final String? professionalResponse;
  final DateTime? professionalRespondedAt;

  const TechnicianWarrantyClaim({
    required this.id,
    required this.orderId,
    required this.warrantyNumber,
    required this.customerName,
    required this.customerPhone,
    required this.serviceDetails,
    required this.issueDetails,
    required this.status,
    required this.durationDays,
    required this.createdAt,
    required this.expiresAt,
    required this.professionalVisitDate,
    required this.professionalResponse,
    required this.professionalRespondedAt,
  });
}

class TechnicianRepository {
  TechnicianRepository([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const _orderColumns =
      'id,customer_id,professional_id,category_name,service_name,order_type,'
      'status,workflow_status,price_offer,currency_code,description,service_date,service_time,'
      'location,created_at,warranty_duration_days,service_started_at,arrived_at,'
      'work_completion_submitted_at';

  Future<List<TechnicianOrder>> fetchRequests(String professionalId) async {
    final openOrders = await _client
        .from('orders')
        .select(_orderColumns)
        .eq('order_type', 'customer_post')
        .inFilter('status', ['waiting', 'pending'])
        .order('created_at', ascending: false);
    final assignedOrders = await _client
        .from('orders')
        .select(_orderColumns)
        .eq('professional_id', professionalId)
        .inFilter('status', [
          'assigned',
          'awaiting_customer_confirmation',
          'completed',
          'cancelled',
        ])
        .order('created_at', ascending: false);
    final applications = await _client
        .from('order_applications')
        .select('id,order_id,status,price_offer,created_at')
        .eq('professional_id', professionalId)
        .order('created_at', ascending: false);

    final applicationByOrderId = <String, Map<String, dynamic>>{};
    for (final application in applications) {
      final orderId = application['order_id'].toString();
      applicationByOrderId.putIfAbsent(orderId, () => application);
    }

    final orderById = <String, Map<String, dynamic>>{
      for (final order in openOrders) order['id'].toString(): order,
      for (final order in assignedOrders) order['id'].toString(): order,
    };
    final missingOrderIds =
        applicationByOrderId.keys
            .where((id) => !orderById.containsKey(id))
            .toList();
    if (missingOrderIds.isNotEmpty) {
      final appliedOrders = await _client
          .from('orders')
          .select(_orderColumns)
          .inFilter('id', missingOrderIds);
      for (final order in appliedOrders) {
        orderById[order['id'].toString()] = order;
      }
    }

    return _toOrders(orderById.values.toList(), applicationByOrderId);
  }

  Future<List<TechnicianOrder>> fetchCompletedOrders(
    String professionalId,
  ) async {
    final orders = await _client
        .from('orders')
        .select('$_orderColumns,updated_at')
        .eq('professional_id', professionalId)
        .eq('status', 'completed')
        .order('updated_at', ascending: false)
        .order('created_at', ascending: false);
    if (orders.isEmpty) return const [];

    final orderIds = orders.map((order) => order['id'].toString()).toList();
    final applications = await _client
        .from('order_applications')
        .select('id,order_id,status,price_offer,created_at')
        .eq('professional_id', professionalId)
        .eq('status', 'accepted')
        .inFilter('order_id', orderIds)
        .order('created_at', ascending: false);
    final applicationsByOrderId = <String, Map<String, dynamic>>{
      for (final application in applications)
        application['order_id'].toString(): Map<String, dynamic>.from(
          application,
        ),
    };

    return _toOrders(orders, applicationsByOrderId, sortByCreatedAt: false);
  }

  Future<TechnicianDashboardData> fetchDashboard(String professionalId) async {
    final requests = await fetchRequests(professionalId);
    final assigned = await _client
        .from('orders')
        .select('id')
        .eq('professional_id', professionalId)
        .inFilter('status', ['assigned', 'awaiting_customer_confirmation']);
    final completed = await _client
        .from('orders')
        .select('id')
        .eq('professional_id', professionalId)
        .eq('status', 'completed');
    final claims = await fetchWarrantyClaims(professionalId);

    return TechnicianDashboardData(
      recentOrders: requests.take(3).toList(),
      pendingApplications:
          requests
              .where((order) => order.applicationStatus == 'pending')
              .length,
      assignedOrders: assigned.length,
      completedOrders: completed.length,
      pendingWarrantyClaims:
          claims.where((claim) => claim.status == 'pending').length,
    );
  }

  Future<List<TechnicianWarrantyClaim>> fetchWarrantyClaims(
    String professionalId,
  ) async {
    final rows = await _client
        .from('warranty_claims')
        .select(
          'id,warranty_id,customer_id,details,status,created_at,professional_visit_date,professional_response,professional_responded_at,service_warranties!inner(order_id,professional_id,warranty_number,service_details,duration_days,expires_at)',
        )
        .eq('service_warranties.professional_id', professionalId)
        .order('created_at', ascending: false);
    if (rows.isEmpty) return const [];

    final customerIds = rows.map((row) => row['customer_id'].toString()).toSet();
    final profiles = await _client
        .from('public_profiles')
        .select('id,name,whatsapp')
        .inFilter('id', customerIds.toList());
    final profileById = {
      for (final profile in profiles) profile['id'].toString(): profile,
    };

    return rows.map((row) {
      final nestedWarranty = row['service_warranties'];
      final warranty = nestedWarranty is List
          ? Map<String, dynamic>.from(nestedWarranty.first as Map)
          : Map<String, dynamic>.from(nestedWarranty as Map);
      final customer = profileById[row['customer_id'].toString()];
      final customerName = customer?['name']?.toString().trim();
      return TechnicianWarrantyClaim(
        id: row['id'].toString(),
        orderId: warranty['order_id'].toString(),
        warrantyNumber: warranty['warranty_number']?.toString() ?? 'Unavailable',
        customerName: customerName?.isNotEmpty == true ? customerName! : 'Customer',
        customerPhone: customer?['whatsapp']?.toString() ?? '',
        serviceDetails: warranty['service_details']?.toString() ?? 'Service',
        issueDetails: row['details']?.toString() ?? '',
        status: row['status']?.toString() ?? 'pending',
        durationDays: (warranty['duration_days'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(row['created_at'].toString()) ?? DateTime.now(),
        expiresAt: DateTime.tryParse(warranty['expires_at'].toString()) ?? DateTime.now(),
        professionalVisitDate: DateTime.tryParse(
          row['professional_visit_date']?.toString() ?? '',
        ),
        professionalResponse: row['professional_response']?.toString(),
        professionalRespondedAt: DateTime.tryParse(
          row['professional_responded_at']?.toString() ?? '',
        ),
      );
    }).toList();
  }

  Future<void> scheduleWarrantyVisit({
    required String claimId,
    required DateTime visitDate,
    required String response,
  }) async {
    final formattedDate = [
      visitDate.year.toString().padLeft(4, '0'),
      visitDate.month.toString().padLeft(2, '0'),
      visitDate.day.toString().padLeft(2, '0'),
    ].join('-');
    await _client.rpc(
      'professional_schedule_warranty_visit',
      params: {
        'p_claim_id': claimId,
        'p_visit_date': formattedDate,
        'p_response': response.trim(),
      },
    );
  }

  Future<TechnicianProfileData> fetchProfile(String professionalId) async {
    final profile =
        await _client
            .from('profiles')
            .select('name,whatsapp,city,area')
            .eq('id', professionalId)
            .maybeSingle();
    final professional =
        await _client
            .from('professionals')
            .select(
              'badge_status,professional_number,approval_status,approval_rejection_reason,availability_status,experience_years,skills',
            )
            .eq('profile_id', professionalId)
            .maybeSingle();
    if (profile == null || professional == null) {
      throw StateError('Professional profile was not found.');
    }

    final services = await _client
        .from('services')
        .select('category_name,price,currency_code,unit')
        .eq('professional_id', professionalId)
        .eq('is_active', true);
    final reviews = await _client
        .from('reviews')
        .select('rating')
        .eq('professional_id', professionalId);
    final completed = await _client
        .from('orders')
        .select('id')
        .eq('professional_id', professionalId)
        .eq('status', 'completed');

    final ratings =
        reviews.map((review) => (review['rating'] as num).toDouble()).toList();
    final serviceCategories =
        services
            .map((service) => service['category_name'].toString())
            .toSet()
            .toList();
    final serviceRates = services
        .where((service) => service['price'] != null)
        .map((service) {
          final amount = (service['price'] as num).toDouble();
          final price =
              amount == amount.roundToDouble()
                  ? amount.toStringAsFixed(0)
                  : amount.toStringAsFixed(2);
          final currency = service['currency_code']?.toString().trim() ?? 'USD';
          final unit = service['unit']?.toString();
          return '$currency $price${unit == null || unit.isEmpty ? '' : ' / $unit'}';
        })
        .toSet()
        .join(' · ');

    return TechnicianProfileData(
      name:
          profile['name']?.toString().trim().isNotEmpty == true
              ? profile['name'].toString().trim()
              : 'Technician',
      technicianId: formatAccountId(
        (professional['professional_number'] as num?)?.toInt(),
      ),
      phone: profile['whatsapp']?.toString() ?? '',
      specialty:
          serviceCategories.isEmpty
              ? 'No active services'
              : serviceCategories.join(', '),
      badgeStatus: professional['badge_status']?.toString() ?? 'none',
      serviceRates: serviceRates.isEmpty ? 'Not provided' : serviceRates,
      averageRating:
          ratings.isEmpty
              ? '—'
              : (ratings.reduce((a, b) => a + b) / ratings.length)
                  .toStringAsFixed(1),
      reviewCount: ratings.length,
      completedJobs: completed.length,
      approvalStatus: professional['approval_status']?.toString() ?? 'pending',
      approvalRejectionReason:
          professional['approval_rejection_reason']?.toString() ?? '',
      availabilityStatus:
          professional['availability_status']?.toString() ?? 'available',
      city: profile['city']?.toString() ?? '',
      area: profile['area']?.toString() ?? '',
      experienceYears: (professional['experience_years'] as num?)?.toInt(),
      skills:
          (professional['skills'] as List? ?? const [])
              .map((skill) => skill.toString())
              .toList(),
    );
  }

  Future<void> setAvailability(bool available) async {
    await _client.rpc(
      'professional_set_availability',
      params: {'p_available': available},
    );
  }

  Future<void> resubmitApplication() async {
    await _client.rpc('professional_resubmit_application');
  }

  Future<void> applyToOrder(String orderId) async {
    await _client.rpc(
      'submit_order_application',
      params: {'p_order_id': orderId, 'p_price_offer': null, 'p_message': null},
    );
  }

  Future<void> cancelAssignedOrder(String orderId) async {
    await _client.rpc('cancel_assigned_order', params: {'p_order_id': orderId});
  }

  Future<List<TechnicianOrder>> _toOrders(
    List<Map<String, dynamic>> orders,
    Map<String, Map<String, dynamic>> applicationsByOrderId, {
    bool sortByCreatedAt = true,
  }) async {
    if (orders.isEmpty) return const [];

    final customerIds =
        orders.map((order) => order['customer_id'].toString()).toSet().toList();
    final customers = await _client
        .from('public_profiles')
        .select('id,name,whatsapp')
        .inFilter('id', customerIds);
    final customerById = {
      for (final customer in customers) customer['id'].toString(): customer,
    };

    final result =
        orders.map((order) {
          final orderId = order['id'].toString();
          return TechnicianOrder.fromMaps(
            order: order,
            application: applicationsByOrderId[orderId],
            customer: customerById[order['customer_id'].toString()],
          );
        }).toList();
    if (sortByCreatedAt) {
      result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return result;
  }
}
