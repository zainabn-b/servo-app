import 'package:flutter_test/flutter_test.dart';
import 'package:home_services_app/customer/order_attachment_path.dart';

void main() {
  test(
    'attachment object paths use UUID segments accepted by Storage policies',
    () {
      const orderId = '123e4567-e89b-42d3-a456-426614174000';
      final uuidPattern =
          r'[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}';

      for (final extension in ['jpg', 'wav']) {
        final path = newOrderAttachmentObjectPath(orderId, extension);
        expect(
          path,
          matches(RegExp('^$uuidPattern/$uuidPattern\\.$extension\$')),
        );
      }
    },
  );
}
