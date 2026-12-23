import 'package:flutter_test/flutter_test.dart';
import 'package:home_services_app/technician/technician_order.dart';

void main() {
  test('TechnicianOrder retains selected warranty duration', () {
    final order = _order(warrantyDurationDays: 30);
    expect(order.warrantyDurationDays, 30);
  });

  test('available and applied request states are distinct', () {
    final available = _order();
    final pending = _order(applicationStatus: 'pending');
    final cancelled = _order(applicationStatus: 'cancelled');

    expect(available.isAvailableToApply, isTrue);
    expect(available.canApply, isTrue);
    expect(pending.isAvailableToApply, isFalse);
    expect(pending.hasApplication, isTrue);
    expect(pending.statusLabel, 'Application Pending');
    expect(cancelled.canApply, isTrue);
    expect(cancelled.isAvailableToApply, isTrue);
    expect(cancelled.statusLabel, 'Application Cancelled');
  });

  test('accepted applications display the assigned order state', () {
    final accepted = _order(
      orderStatus: 'assigned',
      professionalId: 'professional-id',
      applicationStatus: 'accepted',
    );

    expect(accepted.statusLabel, 'Assigned');
    expect(accepted.applicationStatus, 'accepted');
    expect(accepted.canApply, isFalse);
  });

  test('cancelled applications stay in technician history', () {
    final cancelledApplication = _order(applicationStatus: 'cancelled');
    final cancelledAssignedOrder = _order(
      orderStatus: 'cancelled',
      professionalId: 'professional-id',
    );
    final completedForAnotherTechnician = _order(
      orderStatus: 'completed',
      professionalId: 'other-professional',
    );

    expect(cancelledApplication.belongsToHistoryFor('professional-id'), isTrue);
    expect(
      cancelledAssignedOrder.belongsToHistoryFor('professional-id'),
      isTrue,
    );
    expect(
      completedForAnotherTechnician.belongsToHistoryFor('professional-id'),
      isFalse,
    );
  });

  test('completion stays pending until customer confirms it', () {
    final awaiting = _order(
      orderStatus: 'awaiting_customer_confirmation',
      professionalId: 'professional-id',
    );
    expect(
      awaiting.statusLabel,
      'Work Completed – Awaiting Customer Confirmation',
    );
    expect(awaiting.canApply, isFalse);
  });

  test('arrival progress displays the explicit workflow status', () {
    final verified = _order(
      orderStatus: 'assigned',
      workflowStatus: 'arrival_pin_verified',
      professionalId: 'professional-id',
    );
    final arrived = _order(
      orderStatus: 'assigned',
      workflowStatus: 'arrived',
      professionalId: 'professional-id',
    );
    expect(verified.statusLabel, 'Arrival PIN Verified');
    expect(arrived.statusLabel, 'I Have Arrived');
  });
}

TechnicianOrder _order({
  String orderStatus = 'waiting',
  String? professionalId,
  String? applicationStatus,
  int? warrantyDurationDays,
  String? workflowStatus,
}) {
  return TechnicianOrder.fromMaps(
    order: {
      'id': 'order-id',
      'customer_id': 'customer-id',
      'professional_id': professionalId,
      'order_type': 'customer_post',
      'status': orderStatus,
      if (workflowStatus != null) 'workflow_status': workflowStatus,
      'category_name': 'Plumbing',
      'service_name': 'Tap repair',
      'price_offer': null,
      'currency_code': 'PKR',
      'description': null,
      'service_date': null,
      'service_time': null,
      'location': {'address': 'Lahore'},
      'created_at': '2026-12-13T00:00:00Z',
      'warranty_duration_days': warrantyDurationDays,
    },
    application:
        applicationStatus == null
            ? null
            : {'id': 'application-id', 'status': applicationStatus},
  );
}
