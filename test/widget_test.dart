// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:home_services_app/customer/customer_order.dart';
import 'package:home_services_app/main.dart' as servo;

void main() {
  test('CustomerOrder retains customer-post order type', () {
    final order = CustomerOrder.fromRow({
      'id': 'order-id',
      'professional_id': null,
      'order_type': 'customer_post',
      'category_name': 'Plumbing',
      'service_name': 'Repair a leaking tap',
      'status': 'waiting',
      'service_date': null,
      'service_time': null,
      'location': {'address': 'Lahore'},
      'price_offer': null,
      'currency_code': 'PKR',
    }, professionalName: 'Professional');

    expect(order.orderType, 'customer_post');
    expect(order.address, 'Lahore');
  });

  testWidgets('ServO app initializes and launches', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/events'),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/messages'),
      (_) async => null,
    );
    await servo.main();
    addTearDown(Supabase.instance.client.auth.stopAutoRefresh);
    await tester.pump();
    expect(find.text('ServO'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Services at Your Doorstep'), findsOneWidget);
    await tester.tap(find.text('Admin Login'));
    await tester.pumpAndSettle();
    expect(find.text('Login as Admin'), findsOneWidget);
    Supabase.instance.client.auth.stopAutoRefresh();
  });
}
