import 'package:flutter/material.dart';

class TechnicianOrder {
  final String id;
  final String customerId;
  final String? professionalId;
  final String customerName;
  final String customerPhone;
  final String category;
  final String service;
  final String orderType;
  final String orderStatus;
  final String workflowStatus;
  final String? applicationId;
  final String? applicationStatus;
  final double? priceOffer;
  final double? applicationPriceOffer;
  final String currencyCode;
  final String? description;
  final String date;
  final String time;
  final String address;
  final DateTime createdAt;
  final int? warrantyDurationDays;
  final DateTime? serviceStartedAt;
  final DateTime? arrivedAt;
  final DateTime? workCompletionSubmittedAt;

  const TechnicianOrder({
    required this.id,
    required this.customerId,
    required this.professionalId,
    required this.customerName,
    required this.customerPhone,
    required this.category,
    required this.service,
    required this.orderType,
    required this.orderStatus,
    this.workflowStatus = '',
    required this.applicationId,
    required this.applicationStatus,
    required this.priceOffer,
    required this.applicationPriceOffer,
    required this.currencyCode,
    required this.description,
    required this.date,
    required this.time,
    required this.address,
    required this.createdAt,
    this.warrantyDurationDays,
    this.serviceStartedAt,
    this.arrivedAt,
    this.workCompletionSubmittedAt,
  });

  factory TechnicianOrder.fromMaps({
    required Map<String, dynamic> order,
    Map<String, dynamic>? application,
    Map<String, dynamic>? customer,
  }) {
    final location = order['location'];
    final locationMap = location is Map ? location : const {};
    final createdAtValue = DateTime.tryParse(
      order['created_at']?.toString() ?? '',
    );

    return TechnicianOrder(
      id: order['id'].toString(),
      customerId: order['customer_id'].toString(),
      professionalId: order['professional_id']?.toString(),
      customerName:
          customer?['name']?.toString().trim().isNotEmpty == true
              ? customer!['name'].toString().trim()
              : 'Customer',
      customerPhone: customer?['whatsapp']?.toString() ?? '',
      category: order['category_name']?.toString() ?? 'Service',
      service: order['service_name']?.toString() ?? 'Service request',
      orderType: order['order_type']?.toString() ?? '',
      orderStatus: order['status']?.toString() ?? '',
      workflowStatus:
          order['workflow_status']?.toString() ??
          order['status']?.toString() ??
          '',
      applicationId: application?['id']?.toString(),
      applicationStatus: application?['status']?.toString(),
      priceOffer: _toDouble(order['price_offer']),
      applicationPriceOffer: _toDouble(application?['price_offer']),
      currencyCode: order['currency_code']?.toString().trim() ?? 'USD',
      description: order['description']?.toString(),
      date: order['service_date']?.toString() ?? 'Not scheduled',
      time: order['service_time']?.toString() ?? 'Not scheduled',
      address: locationMap['address']?.toString() ?? 'Not provided',
      createdAt: createdAtValue ?? DateTime.fromMillisecondsSinceEpoch(0),
      warrantyDurationDays: (order['warranty_duration_days'] as num?)?.toInt(),
      serviceStartedAt: DateTime.tryParse(
        order['service_started_at']?.toString() ?? '',
      ),
      arrivedAt: DateTime.tryParse(order['arrived_at']?.toString() ?? ''),
      workCompletionSubmittedAt: DateTime.tryParse(
        order['work_completion_submitted_at']?.toString() ?? '',
      ),
    );
  }

  bool get canApply =>
      (applicationId == null || applicationStatus == 'cancelled') &&
      orderType == 'customer_post' &&
      (orderStatus == 'waiting' || orderStatus == 'pending');

  bool get isAvailableToApply => canApply;

  bool get hasApplication => applicationId != null;

  bool belongsToHistoryFor(String professionalId) =>
      (this.professionalId == professionalId &&
          (orderStatus == 'completed' || orderStatus == 'cancelled')) ||
      applicationStatus == 'cancelled';

  String get statusLabel {
    if (workflowStatus == 'arrival_pin_verified') return 'Arrival PIN Verified';
    if (workflowStatus == 'arrived') return 'I Have Arrived';
    if (workflowStatus == 'awaiting_customer_confirmation') {
      return 'Work Completed – Awaiting Customer Confirmation';
    }
    if (orderStatus == 'assigned') return 'Assigned';
    if (orderStatus == 'completed') return 'Completed';
    if (orderStatus == 'cancelled') return 'Cancelled';

    switch (applicationStatus) {
      case 'pending':
        return 'Application Pending';
      case 'accepted':
        return 'Application Accepted';
      case 'cancelled':
        return 'Application Cancelled';
      case 'rejected':
        return 'Application Rejected';
    }
    return orderStatus == 'waiting' || orderStatus == 'pending'
        ? 'Open'
        : orderStatus;
  }

  Color get statusColor {
    switch (statusLabel) {
      case 'Completed':
        return Colors.green;
      case 'Cancelled':
      case 'Application Cancelled':
      case 'Application Rejected':
        return Colors.red;
      case 'Assigned':
      case 'Application Accepted':
        return const Color(0xFF1769E8);
      case 'Application Pending':
        return Colors.orange;
      default:
        return Colors.blueGrey;
    }
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }
}
