import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'local_store.dart';
import 'models.dart';

const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://uxdecunmivoynvikubjv.supabase.co',
);
const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable__--yNM4rl6-eWeggCMYDxg_2szZqrik',
);
const _offlineAccessMaxAge = Duration(hours: 24);

class SecureSupabaseStorage extends LocalStorage {
  static const _persistKey = 'sb-uxdecunmivoynvikubjv-auth-token';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() => _storage.read(key: _persistKey);

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _persistKey);

  @override
  Future<void> persistSession(String persistSessionString) async {
    await _storage.write(key: _persistKey, value: persistSessionString);
  }

  @override
  Future<void> removePersistedSession() async {
    await _storage.delete(key: _persistKey);
  }
}

class AppController extends ChangeNotifier {
  AppController._();

  @visibleForTesting
  factory AppController.forTesting({
    List<Customer> initialCustomers = const [],
  }) {
    final controller = AppController._();
    controller.customers = [...initialCustomers];
    return controller;
  }

  static final AppController instance = AppController._();

  final LocalStore _local = LocalStore.instance;
  final Uuid _uuid = const Uuid();

  SupabaseClient get db => Supabase.instance.client;
  EmployeeProfile? profile;
  bool online = false;
  bool busy = false;
  bool syncing = false;
  bool initialised = false;
  String? errorMessage;
  DateTime? lastSyncedAt;
  int pendingCount = 0;

  List<Customer> customers = [];
  List<JsonMap> payments = [];
  List<JsonMap> monthPayments = [];
  List<JsonMap> dailyPlans = [];
  List<JsonMap> todayTasks = [];
  JsonMap? lastPaymentReceipt;
  String? dashboardDataWarning;
  List<JsonMap> notifications = [];
  List<JsonMap> promises = [];
  List<JsonMap> handovers = [];

  Timer? _connectivityTimer;
  bool _refreshing = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _connectivityTimer?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    if (initialised) return;
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
      authOptions: FlutterAuthClientOptions(localStorage: SecureSupabaseStorage()),
    );

    online = await _probeNetwork();
    final currentUser = db.auth.currentUser;
    if (currentUser != null) {
      if (online) {
        try {
          await _loadAndVerifyProfile(currentUser.id);
          await refreshAll();
        } catch (e) {
          await _restoreOfflineProfile(currentUser.id);
          errorMessage = e.toString();
        }
      } else {
        await _restoreOfflineProfile(currentUser.id);
      }
    }
    initialised = true;
    _connectivityTimer = Timer.periodic(const Duration(seconds: 20), (_) => _networkTick());
    _notify();
  }

  Future<bool> _probeNetwork() async {
    Socket? socket;
    try {
      socket = await Socket.connect(
        Uri.parse(supabaseUrl).host,
        443,
        timeout: const Duration(seconds: 4),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  Future<void> _networkTick() async {
    final wasOnline = online;
    online = await _probeNetwork();
    if (online && !wasOnline && profile != null) {
      try {
        await _loadAndVerifyProfile(profile!.userId);
        await syncPending();
        await refreshAll();
      } catch (e) {
        errorMessage = 'Sinxronlashda xatolik: $e';
      }
      _notify();
      return;
    }
    if (online && profile != null && pendingCount > 0 && !syncing) {
      await syncPending();
    }
    if (wasOnline != online) _notify();
  }

  Future<void> _loadAndVerifyProfile(String userId) async {
    final row = await db
        .from('employee_profiles')
        .select('user_id,full_name,login_name,role,active')
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null || row['active'] != true || row['role'] != 'collector') {
      await db.auth.signOut();
      profile = null;
      throw Exception('Bu ilova faqat faol yig‘uvchi xodimlar uchun. Administrator bilan bog‘laning.');
    }
    profile = EmployeeProfile.fromJson(Map<String, dynamic>.from(row));
    await _local.saveProfile(userId, profile!.toJson(), DateTime.now());
    errorMessage = null;
  }

  Future<void> _restoreOfflineProfile(String userId) async {
    final cached = await _local.readProfile(userId);
    if (cached == null) return;
    final verifiedRaw = cached['_verified_at']?.toString();
    final verifiedAt = DateTime.tryParse(verifiedRaw ?? '');
    if (verifiedAt == null || DateTime.now().toUtc().difference(verifiedAt.toUtc()) > _offlineAccessMaxAge) {
      errorMessage = 'Offline kirish muddati tugagan. Internetga ulanib qayta tekshiring.';
      return;
    }
    final saved = Map<String, dynamic>.from(cached)..remove('_verified_at');
    final restored = EmployeeProfile.fromJson(saved);
    if (!restored.active || restored.role != 'collector' || restored.userId != userId) {
      errorMessage = 'Offline profil xavfsizlik tekshiruvidan o‘tmadi.';
      return;
    }
    profile = restored;
    await _loadLocalSnapshot();
  }

  Future<void> signIn(String loginName, String password) async {
    if (!online && !await _probeNetwork()) {
      online = false;
      throw Exception('Birinchi kirish uchun internet kerak. Oldin online tizimga kirib, portfelni yuklang.');
    }
    online = true;
    final login = loginName.trim().toLowerCase();
    if (login.isEmpty || password.isEmpty) throw Exception('Login va parolni kiriting.');
    final response = await db.auth.signInWithPassword(
      email: '$login@undiruv.local',
      password: password,
    );
    final user = response.user;
    if (user == null) throw Exception('Tizimga kirish yakunlanmadi.');
    try {
      await _loadAndVerifyProfile(user.id);
      await refreshAll();
    } catch (_) {
      if (profile == null) await db.auth.signOut();
      rethrow;
    }
    _notify();
  }

  Future<void> signOut() async {
    final owner = profile?.userId;
    try {
      await db.auth.signOut();
    } finally {
      if (owner != null) await _local.clearOwner(owner);
      await _local.clearAll();
      profile = null;
      customers = [];
      payments = [];
      monthPayments = [];
      dailyPlans = [];
      todayTasks = [];
      lastPaymentReceipt = null;
      dashboardDataWarning = null;
      notifications = [];
      promises = [];
      handovers = [];
      pendingCount = 0;
      lastSyncedAt = null;
      errorMessage = null;
      _notify();
    }
  }

  Future<void> _loadLocalSnapshot() async {
    final userId = profile!.userId;
    customers = (await _local.readRecords(userId, 'customers'))
        .map(Customer.fromJson)
        .where((c) => c.isActive)
        .toList();
    payments = await _local.readRecords(userId, 'payments');
    monthPayments = await _local.readRecords(userId, 'month_payments');
    dailyPlans = await _local.readRecords(userId, 'daily_plans');
    todayTasks = await _local.readRecords(userId, 'today_tasks');
    notifications = await _local.readRecords(userId, 'notifications');
    promises = await _local.readRecords(userId, 'promises');
    handovers = await _local.readRecords(userId, 'handovers');
    pendingCount = await _local.pendingCount(userId);
    _notify();
  }

  Future<void> refreshAll() async {
    if (profile == null || _refreshing) return;
    _refreshing = true;
    busy = true;
    _notify();
    try {
      online = await _probeNetwork();
      if (!online) {
        await _loadLocalSnapshot();
        return;
      }
      final userId = profile!.userId;
      final fetchedCustomers = <JsonMap>[];
      const pageSize = 60;
      var offset = 0;
      while (true) {
        final response = await db.rpc('search_customers_filtered', params: {
          'p_search': null,
          'p_category': null,
          'p_limit': pageSize,
          'p_offset': offset,
        });
        final page = (response as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        fetchedCustomers.addAll(page);
        if (page.length < pageSize) break;
        offset += pageSize;
        if (offset > 60000) throw Exception('Portfel juda katta. Administrator bilan bog‘laning.');
      }
      await _local.replaceRecords(userId, 'customers', fetchedCustomers);
      customers = fetchedCustomers.map(Customer.fromJson).where((c) => c.isActive).toList();

      final fetched = await Future.wait([
        db.from('payments')
            .select('id,contract_id,employee_id,amount,received_at,note,status,client_operation_id')
            .eq('employee_id', userId)
            .order('received_at', ascending: false)
            .limit(500),
        db.from('employee_notifications')
            .select('id,promise_id,contract_id,customer_name,due_date,reminder_date,title,message,read_at,completed_at,created_at')
            .order('created_at', ascending: false)
            .limit(200),
        db.from('customer_payment_promises')
            .select('id,contract_id,employee_id,created_by,due_date,note,status,created_at,updated_at,completed_at')
            .eq('employee_id', userId)
            .order('created_at', ascending: false)
            .limit(300),
        db.from('cash_handovers')
            .select('id,employee_id,cashier_id,handover_date,amount_expected,amount_received,status,note,created_at,accepted_at')
            .eq('employee_id', userId)
            .order('created_at', ascending: false)
            .limit(200),
      ]);
      payments = (fetched[0] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      notifications = (fetched[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      promises = (fetched[2] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      handovers = (fetched[3] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

      // Dashboard datasets are optional: their query failures must not block
      // the collector's core portfolio and payment screens.
      dashboardDataWarning = null;
      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1);
      final nextMonthStart = DateTime(now.year, now.month + 1, 1);
      final todayKey = DateTime(now.year, now.month, now.day).toIso8601String().split('T').first;
      final monthStartKey = monthStart.toIso8601String().split('T').first;
      final nextMonthStartKey = nextMonthStart.toIso8601String().split('T').first;
      try {
        final rows = await db
            .from('payments')
            .select('id,contract_id,employee_id,amount,received_at,note,status,client_operation_id')
            .eq('employee_id', userId)
            .gte('received_at', monthStart.toUtc().toIso8601String())
            .lt('received_at', nextMonthStart.toUtc().toIso8601String())
            .order('received_at', ascending: false)
            .limit(1000);
        monthPayments = rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        if (monthPayments.length == 1000) {
          dashboardDataWarning = 'Oylik ko‘rsatkichlar oxirgi 1 000 ta to‘lov yozuvi asosida hisoblanmoqda.';
        }
      } catch (error) {
        monthPayments = payments.where((row) {
          final date = DateTime.tryParse(row['received_at']?.toString() ?? '')?.toLocal();
          return date != null && !date.isBefore(monthStart) && date.isBefore(nextMonthStart);
        }).toList();
        dashboardDataWarning = 'Oylik to‘lovlarni alohida yuklash amalga oshmadi: $error';
      }
      try {
        final rows = await db
            .from('collection_daily_plans')
            .select('id,monthly_plan_id,employee_id,plan_date,target_amount,actual_amount,weight,is_locked')
            .eq('employee_id', userId)
            .gte('plan_date', monthStartKey)
            .lt('plan_date', nextMonthStartKey)
            .order('plan_date', ascending: true)
            .limit(100);
        dailyPlans = rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (error) {
        dailyPlans = [];
        dashboardDataWarning ??= 'Kunlik rejalar yuklanmadi: $error';
      }
      try {
        final rows = await db
            .from('collection_tasks')
            .select('id,contract_id,employee_id,task_date,due_at,expected_amount,priority,status,result_code,result_note,completed_at')
            .eq('employee_id', userId)
            .eq('task_date', todayKey)
            .order('priority', ascending: true)
            .limit(100);
        todayTasks = rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (error) {
        todayTasks = [];
        dashboardDataWarning ??= 'Bugungi vazifalar yuklanmadi: $error';
      }

      await Future.wait([
        _local.replaceRecords(userId, 'payments', payments),
        _local.replaceRecords(userId, 'month_payments', monthPayments),
        _local.replaceRecords(userId, 'daily_plans', dailyPlans),
        _local.replaceRecords(userId, 'today_tasks', todayTasks),
        _local.replaceRecords(userId, 'notifications', notifications),
        _local.replaceRecords(userId, 'promises', promises),
        _local.replaceRecords(userId, 'handovers', handovers),
      ]);
      pendingCount = await _local.pendingCount(userId);
      lastSyncedAt = DateTime.now();
      errorMessage = null;
    } catch (e) {
      errorMessage = e.toString();
      if (customers.isEmpty) await _loadLocalSnapshot();
      rethrow;
    } finally {
      busy = false;
      _refreshing = false;
      _notify();
    }
  }

  List<String> get categories {
    final values = customers.map((c) => (c.category ?? '').trim()).where((x) => x.isNotEmpty).toSet().toList()..sort();
    return values;
  }

  Future<void> _cacheCustomer(Customer customer) async {
    final index = customers.indexWhere(
      (item) => item.contractId.trim() == customer.contractId.trim(),
    );
    if (index >= 0) {
      final updated = [...customers];
      updated[index] = customer;
      customers = updated;
    } else {
      customers = [...customers, customer];
    }
    // The full offline portfolio is persisted by refreshAll(). Rewriting
    // hundreds of encrypted customer rows whenever one profile is opened
    // blocks the detail screen, so keep this single-row refresh in memory.
  }

  Future<JsonMap> customerDetails(
    String contractId, {
    Customer? initialCustomer,
  }) async {
    // The tapped customer is passed directly from the visible, RLS-filtered
    // portfolio row. Opening its profile never depends on a second lookup.
    Customer? customer = customers
        .where((item) => item.contractId.trim() == contractId.trim())
        .firstOrNull ?? initialCustomer;
    final lookupErrors = <String>[];

    if (online) {
      // Fetch the exact row through the authenticated Data API. This query
      // still obeys the employee's SELECT RLS policy; it does not elevate
      // privileges or bypass row-level security.
      try {
        final row = await db
            .from('customers')
            .select('*')
            .eq('contract_id', contractId.trim())
            .limit(1)
            .maybeSingle()
            .timeout(const Duration(seconds: 10));
        if (row != null) {
          final fetchedCustomer = Customer.fromJson(Map<String, dynamic>.from(row));
          customer = fetchedCustomer;
          await _cacheCustomer(fetchedCustomer);
        }
      } catch (error) {
        lookupErrors.add('Mijoz jadvalidan olish: ${error.toString()}');
      }

      // Compatibility fallback for deployments where direct table SELECT is
      // intentionally unavailable but the assigned-customer RPC is allowed.
      if (customer == null) {
        try {
          final response = await db.rpc('search_customers_filtered', params: {
            'p_search': contractId,
            'p_category': null,
            'p_limit': 60,
            'p_offset': 0,
          }).timeout(const Duration(seconds: 10));
          if (response is List) {
            final rows = response
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList();
            final match = rows
                .where((row) => row['contract_id']?.toString().trim() == contractId.trim())
                .firstOrNull;
            if (match != null) {
              final fetchedCustomer = Customer.fromJson(match);
              customer = fetchedCustomer;
              await _cacheCustomer(fetchedCustomer);
            }
          } else {
            lookupErrors.add('Mijoz qidiruv xizmati kutilmagan javob qaytardi.');
          }
        } catch (error) {
          lookupErrors.add('Mijoz qidiruv xizmati: ${error.toString()}');
        }
      }

      if (customer == null) {
        throw Exception(
          'Mijoz kartasi yuklanmadi. Bu shartnoma yig‘uvchi portfeliga biriktirilmagan yoki serverdan o‘qishga ruxsat yo‘q.'
          '${lookupErrors.isEmpty ? '' : '\\nTafsilot: ${lookupErrors.join(' | ')}'}',
        );
      }

      final warnings = <String>[];
      Future<List<JsonMap>> readRows(
        Future<List<Map<String, dynamic>>> Function() load,
        String label,
      ) async {
        try {
          final rows = await load().timeout(const Duration(seconds: 8));
          return rows.map((row) => Map<String, dynamic>.from(row)).toList();
        } catch (error) {
          warnings.add('$label (${error.toString()})');
          return <JsonMap>[];
        }
      }

      final result = await Future.wait<List<JsonMap>>([
        readRows(
          () => db
              .from('customer_debt_history')
              .select('*')
              .eq('contract_id', contractId)
              .order('recorded_at', ascending: false)
              .limit(20),
          'qarz tarixi',
        ),
        readRows(
          () => db
              .from('payments')
              .select('id,amount,received_at,status,note')
              .eq('contract_id', contractId)
              .order('received_at', ascending: false)
              .limit(20),
          'to‘lovlar tarixi',
        ),
        readRows(
          () => db
              .from('customer_payment_promises')
              .select('id,employee_id,due_date,note,status,created_at,completed_at')
              .eq('contract_id', contractId)
              .order('created_at', ascending: false)
              .limit(20),
          'to‘lov va’dalari',
        ),
      ]);

      return {
        'customer': customer,
        'history': result[0],
        'payments': result[1],
        'promises': result[2],
        'warnings': warnings,
        'offline': false,
      };
    }

    if (customer == null) {
      throw Exception('Mijoz ma’lumoti topilmadi. Internetni tekshirib, portfelni yangilang.');
    }
    return {
      'customer': customer,
      'history': const <JsonMap>[],
      'payments': payments.where((p) => p['contract_id'] == contractId).toList(),
      'promises': promises.where((p) => p['contract_id'] == contractId).toList(),
      'warnings': const <String>[],
      'offline': true,
    };
  }

  Future<bool> recordPayment(Customer customer, double amount, String note) async {
    // Match the web flow: the server applies greatest(0, current_debt - amount).
    // Do not reject a payment only because it is larger than the remaining debt.
    if (amount <= 0 || !amount.isFinite) {
      throw Exception('To‘lov summasi 0 dan katta bo‘lishi kerak.');
    }
    final operationId = _uuid.v4();
    final receivedAt = DateTime.now().toUtc().toIso8601String();
    final payload = {
      'contract_id': customer.contractId,
      'amount': amount,
      'note': note.trim(),
    };

    var savedOnline = false;
    String? serverPaymentId;
    if (online) {
      try {
        // The operation UUID makes a retry safe if the request reaches the
        // database but the network drops before the response reaches the app.
        final response = await db.rpc('record_customer_payment_offline', params: {
          'p_contract_id': customer.contractId,
          'p_amount': amount,
          'p_note': note.trim().isEmpty ? null : note.trim(),
          'p_operation_id': operationId,
        }).timeout(const Duration(seconds: 20));
        serverPaymentId = response?.toString();
        // From this line on the payment is confirmed by the database.
        // Local-cache or subsequent refresh failures must never make the
        // operator believe that the payment itself failed.
        savedOnline = true;
      } catch (error) {
        // Database validation/permission errors must be shown to the user.
        // Transport errors are queued with the same idempotency key so a
        // later retry cannot record the same payment twice.
        if (error is SocketException ||
            error is HttpException ||
            error is TimeoutException) {
          online = await _probeNetwork();
        } else {
          rethrow;
        }
      }
    }

    if (savedOnline) {
      try {
        await _cachePaymentRow(
          id: serverPaymentId ?? 'local:$operationId',
          operationId: operationId,
          contractId: customer.contractId,
          amount: amount,
          note: note,
          receivedAt: receivedAt,
          status: 'collected',
        );
        await _applyLocalDebt(customer.contractId, -amount);
      } catch (cacheError) {
        errorMessage =
            'To‘lov serverga saqlandi. Telefon keshi yangilanmadi: $cacheError';
        _notify();
      }
      // A successful payment must remain successful even when local cache,
      // dashboard, portfolio, or history refresh fails afterwards.
      try {
        await refreshAll();
      } catch (refreshError) {
        errorMessage =
            'To‘lov serverga saqlandi, lekin ma’lumotlarni yangilashda xatolik: $refreshError';
        _notify();
      }
      return true;
    }

    await _local.enqueue(
      profile!.userId,
      'payment',
      payloadWithId(payload, operationId),
    );
    await _cachePaymentRow(
      id: 'local:$operationId',
      operationId: operationId,
      contractId: customer.contractId,
      amount: amount,
      note: note,
      receivedAt: receivedAt,
      status: 'pending_sync',
    );
    await _applyLocalDebt(customer.contractId, -amount);
    pendingCount = await _local.pendingCount(profile!.userId);
    _notify();
    return false;
  }

  JsonMap payloadWithId(JsonMap payload, String id) => {...payload, '_operation_id': id};

  Future<void> _cachePaymentRow({
    required String id,
    required String operationId,
    required String contractId,
    required double amount,
    required String note,
    required String receivedAt,
    required String status,
  }) async {
    final row = <String, dynamic>{
      'id': id,
      'contract_id': contractId,
      'employee_id': profile!.userId,
      'amount': amount,
      'received_at': receivedAt,
      'note': note.trim().isEmpty ? null : note.trim(),
      'status': status,
      'client_operation_id': operationId,
    };
    lastPaymentReceipt = Map<String, dynamic>.from(row);
    payments = [
      row,
      ...payments.where(
        (payment) =>
            payment['client_operation_id']?.toString() != operationId,
      ),
    ];
    monthPayments = [
      row,
      ...monthPayments.where(
        (payment) =>
            payment['client_operation_id']?.toString() != operationId,
      ),
    ];
    await Future.wait([
      _local.replaceRecords(profile!.userId, 'payments', payments),
      _local.replaceRecords(profile!.userId, 'month_payments', monthPayments),
    ]);
  }

  Future<void> _applyLocalDebt(String contractId, double delta) async {
    customers = customers.map((customer) {
      return customer.contractId.trim() == contractId.trim()
          ? customer.copyWith(
              currentDebt: (customer.currentDebt + delta)
                  .clamp(0, double.infinity)
                  .toDouble(),
            )
          : customer;
    }).toList();
    await _local.replaceRecords(
      profile!.userId,
      'customers',
      customers.map((customer) => customer.toJson()).toList(),
    );
  }

  Future<void> syncPending() async {
    if (profile == null || syncing) return;
    online = await _probeNetwork();
    if (!online) return;
    syncing = true;
    _notify();
    try {
      final queue = await _local.queued(profile!.userId);
      for (final op in queue) {
        if (op.type != 'payment') continue;
        final payload = op.payload;
        final operationId = payload['_operation_id']?.toString() ?? op.id;
        try {
          await db.rpc('record_customer_payment_offline', params: {
            'p_contract_id': payload['contract_id'],
            'p_amount': payload['amount'],
            'p_note': (payload['note']?.toString().trim().isEmpty ?? true) ? null : payload['note'],
            'p_operation_id': operationId,
          });
          await _local.updateOperation(op.id, status: 'synced', attempts: op.attempts + 1);
        } catch (e) {
          final stillOnline = await _probeNetwork();
          await _local.updateOperation(
            op.id,
            status: stillOnline ? 'failed' : 'pending',
            attempts: op.attempts + 1,
            error: e.toString(),
          );
          if (!stillOnline) break;
        }
      }
      await refreshAll();
    } finally {
      syncing = false;
      pendingCount = await _local.pendingCount(profile!.userId);
      _notify();
    }
  }

  Future<void> retryFailedOperations() async {
    if (profile == null) return;
    final queue = await _local.queued(profile!.userId);
    for (final op in queue.where((o) => o.status == 'failed')) {
      await _local.updateOperation(op.id, status: 'pending', attempts: op.attempts, error: null);
    }
    await syncPending();
  }

  Future<void> updateCustomerContact(Customer customer, String address, List<String> phones) async {
    if (!online) throw Exception('Telefon va manzilni yangilash uchun internet kerak.');
    await db.rpc('update_customer_contact', params: {
      'p_contract_id': customer.contractId,
      'p_address': address,
      'p_phone_numbers': phones,
    });
    await refreshAll();
  }

  Future<void> createPromise(Customer customer, DateTime dueDate, String note) async {
    if (!online) throw Exception('To‘lov va’dasini yuborish uchun internet kerak.');
    await db.rpc('create_customer_payment_promise', params: {
      'p_contract_id': customer.contractId,
      'p_due_date': dueDate.toIso8601String().split('T').first,
      'p_note': note,
    });
    await refreshAll();
  }

  Future<void> completePromise(String promiseId) async {
    if (!online) throw Exception('Va’dani yangilash uchun internet kerak.');
    await db.rpc('complete_customer_payment_promise', params: {'p_promise_id': promiseId});
    await refreshAll();
  }

  Future<void> markNotificationRead(String id) async {
    if (!online) throw Exception('Eslatmani yangilash uchun internet kerak.');
    await db.rpc('mark_employee_notification_read', params: {'p_notification_id': id});
    notifications = notifications.map((row) {
      if (row['id'] == id) return {...row, 'read_at': DateTime.now().toUtc().toIso8601String()};
      return row;
    }).toList();
    await _local.replaceRecords(profile!.userId, 'notifications', notifications);
    _notify();
  }

  Future<void> submitCashHandover(List<String> paymentIds, String note) async {
    if (!online) throw Exception('Kassaga topshirish internet orqali tasdiqlanadi.');
    if (paymentIds.isEmpty) throw Exception('Topshiriladigan to‘lovlarni tanlang.');
    await db.rpc('create_cash_handover', params: {
      'p_payment_ids': paymentIds,
      'p_note': note.trim().isEmpty ? null : note.trim(),
    });
    await refreshAll();
  }

  List<JsonMap> get unhandedPayments => payments.where((p) => p['status'] == 'collected').toList();

  Future<List<OfflineOperation>> get syncQueue async {
    if (profile == null) return const [];
    return _local.queued(profile!.userId);
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
