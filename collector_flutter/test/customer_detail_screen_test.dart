import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:undiruv_collector/core/app_controller.dart';
import 'package:undiruv_collector/core/models.dart';
import 'package:undiruv_collector/screens/customer_detail_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('uz_UZ');
  });

  group('CustomerDetailScreen', () {
    testWidgets(
      'renders the tapped customer immediately from its route snapshot',
      (tester) async {
        final customer = Customer(
          contractId: 'TEST-2026-001',
          customerName: 'TEST MIJOZ',
          currentDebt: 1250000,
          isActive: true,
          category: 'Maishiy texnika',
          contractDate: '2026-11-15',
          products: 'Kir yuvish mashinasi',
          overdueMonths: '2',
          scheduleDebt: 1500000,
          monthlyPayment: 250000,
          assignedEmployee: 'test-user',
          assignedEmployeeName: 'Test yig‘uvchi',
          address: 'Test manzil',
          phoneNumbers: const ['+998901234567'],
          sourceLastNote: 'Test izoh',
          lastPortfolioDebt: 1400000,
          lastPortfolioImportedAt: '2026-12-20T08:00:00Z',
          updatedAt: '2026-12-26T08:00:00Z',
        );
        final controller = AppController.forTesting();

        await tester.pumpWidget(
          MaterialApp(
            home: CustomerDetailScreen(
              controller: controller,
              contractId: customer.contractId,
              initialCustomer: customer,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('TEST MIJOZ'), findsWidgets);
        expect(find.text('TEST-2026-001'), findsWidgets);
        expect(find.text('Mijoz kategoriyasi'), findsOneWidget);
        expect(find.text('Mahsulotlar'), findsOneWidget);
        expect(find.text('Joriy jami qarz'), findsOneWidget);
        expect(find.text('To‘lov kiritish'), findsOneWidget);

        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('To‘lovlar tarixi'),
          260,
          scrollable: scrollable,
        );
        expect(find.text('To‘lovlar tarixi'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Qarz o‘zgarishlari'),
          260,
          scrollable: scrollable,
        );
        expect(find.text('Qarz o‘zgarishlari'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('To‘lov va’dalari'),
          260,
          scrollable: scrollable,
        );
        expect(find.text('To‘lov va’dalari'), findsOneWidget);

        controller.dispose();
      },
    );
  });
}
