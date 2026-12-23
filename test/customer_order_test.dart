import 'package:flutter_test/flutter_test.dart';
import 'package:home_services_app/customer/customer_order.dart';

void main() {
  test('CustomerOrder retains warranty duration and verified start time', () {
    final order = CustomerOrder.fromRow({
      'id': 'completed-order',
      'professional_id': 'professional-id',
      'order_type': 'customer_request',
      'category_name': 'Electrical',
      'service_name': 'Repair',
      'status': 'completed',
      'service_date': null,
      'service_time': null,
      'location': {'address': 'Lahore'},
      'price_offer': 1000,
      'currency_code': 'PKR',
      'warranty_duration_days': 15,
      'service_started_at': '2026-12-13T10:00:00Z',
    }, professionalName: 'Professional');

    expect(order.warrantyDurationDays, 15);
    expect(order.serviceStartedAt, DateTime.parse('2026-12-13T10:00:00Z'));
  });

  test(
    'booking status labels and available actions match persisted statuses',
    () {
      final waiting = _order('waiting');
      final pending = _order('pending');
      final assigned = _order('assigned');
      final pinVerified = _order(
        'assigned',
        workflowStatus: 'arrival_pin_verified',
      );
      final arrived = _order('assigned', workflowStatus: 'arrived');
      final awaitingConfirmation = _order('awaiting_customer_confirmation');
      final completed = _order('completed');
      final cancelled = _order('cancelled');

      expect(waiting.statusLabel, 'Waiting');
      expect(waiting.canCancel, isTrue);
      expect(waiting.canComplete, isFalse);

      expect(pending.statusLabel, 'Pending');
      expect(pending.canCancel, isTrue);
      expect(pending.canComplete, isFalse);

      expect(assigned.statusLabel, 'Assigned');
      expect(pinVerified.statusLabel, 'Arrival PIN Verified');
      expect(arrived.statusLabel, 'I Have Arrived');
      expect(assigned.canCancel, isTrue);
      expect(assigned.canComplete, isFalse);
      expect(
        assigned.canCompleteWithState(
          technicianVerified: true,
          warrantySelected: true,
          legacyApproval: false,
        ),
        isFalse,
      );
      expect(
        assigned.canCompleteWithState(
          technicianVerified: false,
          warrantySelected: false,
          legacyApproval: true,
        ),
        isTrue,
      );
      expect(
        assigned.canCompleteWithState(
          technicianVerified: true,
          warrantySelected: false,
          legacyApproval: false,
        ),
        isFalse,
      );

      expect(completed.statusLabel, 'Completed');
      expect(completed.canCancel, isFalse);
      expect(completed.canComplete, isFalse);

      expect(cancelled.statusLabel, 'Cancelled');
      expect(cancelled.canCancel, isFalse);
      expect(cancelled.canComplete, isFalse);
      expect(
        awaitingConfirmation.statusLabel,
        'Work Completed – Awaiting Customer Confirmation',
      );
      expect(awaitingConfirmation.canComplete, isTrue);
      expect(awaitingConfirmation.canCancel, isFalse);
      expect(
        completed.canCompleteWithState(
          technicianVerified: false,
          warrantySelected: false,
          legacyApproval: true,
        ),
        isFalse,
      );
    },
  );
}

CustomerOrder _order(String status, {String? workflowStatus}) {
  return CustomerOrder.fromRow({
    'id': 'order-id',
    'professional_id':
        status == 'waiting' || status == 'pending' ? null : 'professional-id',
    'order_type': 'customer_post',
    'category_name': 'Plumbing',
    'service_name': 'Tap repair',
    'status': status,
    if (workflowStatus != null) 'workflow_status': workflowStatus,
    'service_date': null,
    'service_time': null,
    'location': {'address': 'Lahore'},
    'price_offer': null,
    'currency_code': 'PKR',
  }, professionalName: 'Professional');
}
