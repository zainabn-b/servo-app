import 'package:flutter/material.dart';

class CustomerOrder {
  final String id;
  final String professionalId;
  final String professionalName;
  final String professionalNumber;
  final String customerName;
  final String orderType;
  final String categoryName;
  final String serviceName;
  final String status;
  final String workflowStatus;
  final String? serviceDate;
  final String? serviceTime;
  final String address;
  final double? priceOffer;
  final String currencyCode;
  final int? serviceHours;
  final int? warrantyDurationDays;
  final DateTime? serviceStartedAt;
  final DateTime? arrivedAt;
  final DateTime? workCompletionSubmittedAt;
  final DateTime? customerConfirmedAt;
  final String? completionIssueReportId;

  const CustomerOrder({
    required this.id,
    required this.professionalId,
    required this.professionalName,
    this.professionalNumber = '',
    this.customerName = 'Customer',
    required this.orderType,
    required this.categoryName,
    required this.serviceName,
    required this.status,
    this.workflowStatus = '',
    required this.serviceDate,
    required this.serviceTime,
    required this.address,
    required this.priceOffer,
    required this.currencyCode,
    this.serviceHours,
    this.warrantyDurationDays,
    this.serviceStartedAt,
    this.arrivedAt,
    this.workCompletionSubmittedAt,
    this.customerConfirmedAt,
    this.completionIssueReportId,
  });

  factory CustomerOrder.fromRow(
    Map<String, dynamic> row, {
    required String professionalName,
    String professionalNumber = '',
    String customerName = 'Customer',
  }) {
    final location = row['location'];
    final address =
        location is Map
            ? location['address']?.toString()
            : location?.toString();

    return CustomerOrder(
      id: row['id'] as String,
      professionalId: row['professional_id'] as String? ?? '',
      professionalName: professionalName,
      professionalNumber: professionalNumber,
      customerName: customerName,
      orderType: row['order_type'] as String? ?? 'customer_request',
      categoryName: row['category_name'] as String,
      serviceName: row['service_name'] as String,
      status: row['status'] as String,
      workflowStatus:
          row['workflow_status'] as String? ?? row['status'] as String,
      serviceDate: row['service_date'] as String?,
      serviceTime: row['service_time'] as String?,
      address:
          address?.trim().isNotEmpty == true ? address!.trim() : 'Not provided',
      priceOffer: (row['price_offer'] as num?)?.toDouble(),
      currencyCode: (row['currency_code'] as String? ?? '').trim(),
      serviceHours: (row['service_hours'] as num?)?.toInt(),
      warrantyDurationDays: (row['warranty_duration_days'] as num?)?.toInt(),
      serviceStartedAt: DateTime.tryParse(
        row['service_started_at']?.toString() ?? '',
      ),
      arrivedAt: DateTime.tryParse(row['arrived_at']?.toString() ?? ''),
      workCompletionSubmittedAt: DateTime.tryParse(
        row['work_completion_submitted_at']?.toString() ?? '',
      ),
      customerConfirmedAt: DateTime.tryParse(
        row['customer_confirmed_at']?.toString() ?? '',
      ),
      completionIssueReportId: row['completion_issue_report_id']?.toString(),
    );
  }

  bool get canCancel =>
      status == 'waiting' || status == 'pending' || status == 'assigned';

  bool get canComplete => status == 'awaiting_customer_confirmation';

  bool canCompleteWithState({
    required bool technicianVerified,
    required bool warrantySelected,
    required bool legacyApproval,
  }) =>
      (canComplete || (legacyApproval && status == 'assigned')) &&
      (legacyApproval || (technicianVerified && warrantySelected));

  String get statusLabel => switch (workflowStatus.isEmpty
      ? status
      : workflowStatus) {
    'waiting' => 'Waiting',
    'pending' => 'Pending',
    'assigned' => 'Assigned',
    'arrival_pin_verified' => 'Arrival PIN Verified',
    'arrived' => 'I Have Arrived',
    'awaiting_customer_confirmation' =>
      'Work Completed – Awaiting Customer Confirmation',
    'completed' => 'Completed',
    'cancelled' => 'Cancelled',
    _ => status,
  };

  Color get statusColor => switch (workflowStatus.isEmpty
      ? status
      : workflowStatus) {
    'waiting' || 'pending' => Colors.orange,
    'assigned' => const Color(0xFF1769E8),
    'arrival_pin_verified' || 'arrived' => Colors.teal,
    'awaiting_customer_confirmation' => Colors.deepOrange,
    'completed' => Colors.green,
    'cancelled' => Colors.red,
    _ => Colors.grey,
  };

  String get priceLabel {
    if (priceOffer == null) return 'Price on request';
    final amount =
        priceOffer == priceOffer!.roundToDouble()
            ? priceOffer!.toStringAsFixed(0)
            : priceOffer!.toStringAsFixed(2);
    final prefix = switch (currencyCode.toUpperCase()) {
      'USD' => '\$',
      '' => '',
      _ => '$currencyCode ',
    };
    return '$prefix$amount';
  }

  String get scheduleLabel {
    final date = serviceDate?.trim() ?? '';
    final time = serviceTime?.trim() ?? '';
    if (date.isEmpty && time.isEmpty) return 'Schedule not set';
    if (date.isEmpty) return time;
    if (time.isEmpty) return date;
    return '$date at $time';
  }
}
