import 'package:flutter_test/flutter_test.dart';
import 'package:undiruv_collector/core/models.dart';

void main() {
  group('Customer model', () {
    test('parses the portfolio record and phones', () {
      final customer = Customer.fromJson({
        'contract_id': 'CN-001',
        'customer_name': 'Test Mijoz',
        'current_debt': 1250000,
        'is_active': true,
        'phone_numbers': ['+998901112233', '+998907778899'],
      });

      expect(customer.contractId, 'CN-001');
      expect(customer.customerName, 'Test Mijoz');
      expect(customer.currentDebt, 1250000);
      expect(customer.phoneNumbers, hasLength(2));
      expect(customer.isActive, isTrue);
    });

    test('handles missing optional data safely', () {
      final customer = Customer.fromJson({
        'contract_id': 'CN-002',
        'customer_name': 'Test',
        'current_debt': null,
        'is_active': false,
      });

      expect(customer.currentDebt, 0);
      expect(customer.phoneNumbers, isEmpty);
      expect(customer.isActive, isFalse);
    });
  });
}
