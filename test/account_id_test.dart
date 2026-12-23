import 'package:flutter_test/flutter_test.dart';
import 'package:home_services_app/account_id.dart';

void main() {
  group('formatAccountId', () {
    test('pads customer and technician sequence values to four digits', () {
      expect(formatAccountId(1), '0001');
      expect(formatAccountId(2), '0002');
      expect(formatAccountId(1001), '1001');
    });

    test('does not truncate IDs and handles missing values', () {
      expect(formatAccountId(10000), '10000');
      expect(formatAccountId(null), 'Not assigned');
    });
  });
}
