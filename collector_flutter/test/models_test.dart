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

    test('parses numeric strings and keeps formatters safe', () {
      final customer = Customer.fromJson({
        'contract_id': 'CN-003',
        'customer_name': 'Test',
        'current_debt': '450000.75',
        'schedule_debt': '500000',
        'monthly_payment': 25000,
        'is_active': true,
        'phone_numbers': '+998901112233',
      });

      expect(customer.currentDebt, 450000.75);
      expect(customer.scheduleDebt, 500000);
      expect(customer.monthlyPayment, 25000);
      expect(customer.phoneNumbers, isEmpty);
      expect(money(customer.currentDebt), contains('so‘m'));
      expect(dateUz('2026-12-26'), isNotEmpty);
      expect(dateTimeUz('not-a-date'), 'not-a-date');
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
