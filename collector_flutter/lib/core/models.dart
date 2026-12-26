import 'package:intl/intl.dart';

typedef JsonMap = Map<String, dynamic>;

class EmployeeProfile {
  const EmployeeProfile({
    required this.userId,
    required this.fullName,
    required this.loginName,
    required this.role,
    required this.active,
  });
  final String userId;
  final String fullName;
  final String loginName;
  final String role;
  final bool active;

  factory EmployeeProfile.fromJson(JsonMap json) => EmployeeProfile(
        userId: json['user_id']?.toString() ?? '',
        fullName: json['full_name']?.toString() ?? '',
        loginName: json['login_name']?.toString() ?? '',
        role: json['role']?.toString() ?? '',
        active: json['active'] == true,
      );

  JsonMap toJson() => {
        'user_id': userId,
        'full_name': fullName,
        'login_name': loginName,
        'role': role,
        'active': active,
      };
}

class Customer {
  const Customer({
    required this.contractId,
    required this.customerName,
    required this.currentDebt,
    required this.isActive,
    this.category,
    this.contractDate,
    this.products,
    this.overdueMonths,
    this.scheduleDebt,
    this.monthlyPayment,
    this.assignedEmployee,
    this.assignedEmployeeName,
    this.address,
    this.phoneNumbers = const [],
    this.sourceLastNote,
    this.lastPortfolioDebt,
    this.lastPortfolioImportedAt,
    this.updatedAt,
  });

  final String contractId;
  final String customerName;
  final double currentDebt;
  final bool isActive;
  final String? category;
  final String? contractDate;
  final String? products;
  final String? overdueMonths;
  final double? scheduleDebt;
  final double? monthlyPayment;
  final String? assignedEmployee;
  final String? assignedEmployeeName;
  final String? address;
  final List<String> phoneNumbers;
  final String? sourceLastNote;
  final double? lastPortfolioDebt;
  final String? lastPortfolioImportedAt;
  final String? updatedAt;

  factory Customer.fromJson(JsonMap json) {
    final phones = json['phone_numbers'];
    return Customer(
      contractId: json['contract_id']?.toString() ?? '',
      customerName: json['customer_name']?.toString() ?? '',
      currentDebt: _num(json['current_debt']),
      isActive: json['is_active'] == true,
      category: _str(json['category']),
      contractDate: _str(json['contract_date']),
      products: _str(json['products']),
      overdueMonths: _str(json['overdue_months']),
      scheduleDebt: json['schedule_debt'] == null ? null : _num(json['schedule_debt']),
      monthlyPayment: json['monthly_payment'] == null ? null : _num(json['monthly_payment']),
      assignedEmployee: _str(json['assigned_employee']),
      assignedEmployeeName: _str(json['assigned_employee_name']),
      address: _str(json['address']),
      phoneNumbers: phones is List ? phones.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList() : const [],
      sourceLastNote: _str(json['source_last_note']),
      lastPortfolioDebt: json['last_portfolio_debt'] == null ? null : _num(json['last_portfolio_debt']),
      lastPortfolioImportedAt: _str(json['last_portfolio_imported_at']),
      updatedAt: _str(json['updated_at']),
    );
  }

  JsonMap toJson() => {
        'contract_id': contractId,
        'customer_name': customerName,
        'current_debt': currentDebt,
        'is_active': isActive,
        'category': category,
        'contract_date': contractDate,
        'products': products,
        'overdue_months': overdueMonths,
        'schedule_debt': scheduleDebt,
        'monthly_payment': monthlyPayment,
        'assigned_employee': assignedEmployee,
        'assigned_employee_name': assignedEmployeeName,
        'address': address,
        'phone_numbers': phoneNumbers,
        'source_last_note': sourceLastNote,
        'last_portfolio_debt': lastPortfolioDebt,
        'last_portfolio_imported_at': lastPortfolioImportedAt,
        'updated_at': updatedAt,
      };

  Customer copyWith({double? currentDebt, String? address, List<String>? phoneNumbers}) => Customer(
        contractId: contractId,
        customerName: customerName,
        currentDebt: currentDebt ?? this.currentDebt,
        isActive: isActive,
        category: category,
        contractDate: contractDate,
        products: products,
        overdueMonths: overdueMonths,
        scheduleDebt: scheduleDebt,
        monthlyPayment: monthlyPayment,
        assignedEmployee: assignedEmployee,
        assignedEmployeeName: assignedEmployeeName,
        address: address ?? this.address,
        phoneNumbers: phoneNumbers ?? this.phoneNumbers,
        sourceLastNote: sourceLastNote,
        lastPortfolioDebt: lastPortfolioDebt,
        lastPortfolioImportedAt: lastPortfolioImportedAt,
        updatedAt: updatedAt,
      );

  static double _num(dynamic value) => double.tryParse(value?.toString() ?? '') ?? 0;
  static String? _str(dynamic value) => value == null ? null : value.toString();
}

class OfflineOperation {
  const OfflineOperation({
    required this.id,
    required this.type,
    required this.payload,
    required this.status,
    required this.attempts,
    required this.createdAt,
    this.lastError,
  });
  final String id;
  final String type;
  final JsonMap payload;
  final String status;
  final int attempts;
  final DateTime createdAt;
  final String? lastError;
}

String money(num? value) {
  final amount = value ?? 0;
  try {
    return NumberFormat('#,##0.##', 'uz_UZ').format(amount) + ' so‘m';
  } catch (_) {
    return amount.toString() + ' so‘m';
  }
}

String dateTimeUz(dynamic raw) {
  if (raw == null) return '—';
  final date = DateTime.tryParse(raw.toString());
  if (date == null) return raw.toString();
  try {
    return DateFormat('dd.MM.yyyy HH:mm', 'uz_UZ').format(date.toLocal());
  } catch (_) {
    return date.toLocal().toString();
  }
}

String dateUz(dynamic raw) {
  if (raw == null) return '—';
  final date = DateTime.tryParse(raw.toString());
  if (date == null) return raw.toString();
  try {
    return DateFormat('dd.MM.yyyy', 'uz_UZ').format(date);
  } catch (_) {
    return date.toLocal().toString();
  }
}
