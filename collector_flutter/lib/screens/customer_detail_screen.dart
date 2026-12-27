import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_controller.dart';
import '../core/models.dart';
import '../main.dart';

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({
    super.key,
    required this.controller,
    required this.contractId,
    this.initialCustomer,
  });
  final AppController controller;
  final String contractId;
  final Customer? initialCustomer;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  Customer? _customer;
  bool _loading = true;
  bool _savingPayment = false;
  bool _offline = false;
  String? _loadError;
  List<JsonMap> _history = const [];
  List<JsonMap> _paymentRows = const [];
  List<JsonMap> _promiseRows = const [];
  List<String> _warnings = const [];

  @override
  void initState() {
    super.initState();
    _customer = widget.initialCustomer ?? _findCachedCustomer();
    _loadDetails();
  }

  Customer? _findCachedCustomer() {
    for (final customer in widget.controller.customers) {
      if (customer.contractId.trim() == widget.contractId.trim()) {
        return customer;
      }
    }
    return null;
  }

  List<JsonMap> _safeRows(dynamic value) {
    if (value is! Iterable) return const [];
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  double? _safeNumber(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().replaceAll(',', '.') ?? '');
  }

  Future<void> _loadDetails() async {
    _loading = true;
    _loadError = null;
    try {
      final data = await widget.controller.customerDetails(
        widget.contractId,
        initialCustomer: _customer ?? widget.initialCustomer,
      );
      final rawCustomer = data['customer'];
      final Customer loadedCustomer;
      if (rawCustomer is Customer) {
        loadedCustomer = rawCustomer;
      } else if (rawCustomer is Map) {
        loadedCustomer = Customer.fromJson(
          Map<String, dynamic>.from(rawCustomer),
        );
      } else {
        throw const FormatException(
          'Server mijoz kartasi uchun yaroqli ma’lumot qaytarmadi.',
        );
      }

      if (!mounted) return;
      setState(() {
        _customer = loadedCustomer;
        _history = _safeRows(data['history']);
        _paymentRows = _safeRows(data['payments']);
        _promiseRows = _safeRows(data['promises']);
        _warnings = data['warnings'] is Iterable
            ? (data['warnings'] as Iterable)
                .map((item) => item.toString())
                .toList()
            : const [];
        _offline = data['offline'] == true;
        _loadError = null;
        _loading = false;
      });
    } catch (error, stackTrace) {
      debugPrint('UNDIRUV customer detail load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _loadError = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void reload() {
    setState(() {
      _customer = _findCachedCustomer() ?? _customer;
      _loading = true;
      _loadError = null;
    });
    _loadDetails();
  }

  Future<void> showPayment(Customer customer) async {
    if (_savingPayment) return;
    final amount = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('To‘lov kiritish', style: TextStyle(fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(customer.customerName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text('Shartnoma: ' + customer.contractId, style: const TextStyle(fontSize: 10, color: muted)),
            const SizedBox(height: 6),
            Text('Qoldiq qarz: ' + money(customer.currentDebt), style: const TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), autofocus: true, decoration: const InputDecoration(labelText: 'To‘lov summasi', hintText: '0')),
            const SizedBox(height: 10),
            TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'Izoh (ixtiyoriy)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Saqlash')),
        ],
      ),
    );
    if (ok != true || !mounted) {
      amount.dispose();
      note.dispose();
      return;
    }
    final value = double.tryParse(amount.text.replaceAll(' ', '').replaceAll(',', '.'));
    if (value == null || value <= 0 || !value.isFinite) {
      amount.dispose();
      note.dispose();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('To‘lov summasini to‘g‘ri kiriting.')));
      return;
    }
    setState(() => _savingPayment = true);
    try {
      final synced = await widget.controller.recordPayment(customer, value, note.text);
      if (!mounted) return;
      final receipt = widget.controller.lastPaymentReceipt == null
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(widget.controller.lastPaymentReceipt!);
      await _showPaymentReceipt(customer, receipt, synced);
      if (mounted) reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      amount.dispose();
      note.dispose();
      if (mounted) setState(() => _savingPayment = false);
    }
  }


  Future<void> _showPaymentReceipt(
    Customer customer,
    JsonMap receipt,
    bool synced,
  ) async {
    final paymentId = receipt['id']?.toString() ?? '—';
    final operationId = receipt['client_operation_id']?.toString() ?? '—';
    final amount = receipt['amount'] is num
        ? (receipt['amount'] as num).toDouble()
        : double.tryParse(receipt['amount']?.toString() ?? '') ?? 0;
    final receivedAt = dateTimeUz(receipt['received_at']);
    final offline = !synced ||
        receipt['status']?.toString() == 'pending_sync' ||
        paymentId.startsWith('local:');
    final receiptText = [
      'UNDIRUV PRO — TO‘LOV CHEKI',
      'Holat: ${offline ? 'Telefon xotirasida · sinxronlash kutilmoqda' : 'Serverda tasdiqlangan'}',
      'Mijoz: ${customer.customerName}',
      'Shartnoma: ${customer.contractId}',
      'Summa: ${money(amount)}',
      'Sana: $receivedAt',
      'To‘lov ID: $paymentId',
      'Amaliyot ID: $operationId',
      if ((receipt['note'] ?? '').toString().trim().isNotEmpty)
        'Izoh: ${receipt['note']}',
      if (offline)
        'Eslatma: Bu vaqtinchalik mahalliy chek. Serverga yetkazilgach, sinxronlash holatini tekshiring.',
    ].join('\n');

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(children: [
          Icon(
            offline ? Icons.cloud_upload_outlined : Icons.verified_rounded,
            color: offline ? const Color(0xFF9A6700) : const Color(0xFF15803D),
          ),
          const SizedBox(width: 9),
          const Expanded(child: Text('To‘lov cheki', style: TextStyle(fontWeight: FontWeight.w800))),
        ]),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: offline ? const Color(0xFFFFF7E6) : const Color(0xFFECFDF3),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  offline ? 'OFFLINE · SINXRONLASH KUTILMOQDA' : 'SERVER TOMONIDAN TASDIQLANGAN',
                  style: TextStyle(
                    color: offline ? const Color(0xFF815B16) : const Color(0xFF166534),
                    fontWeight: FontWeight.w900,
                    fontSize: 10,
                    letterSpacing: .4,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(customer.customerName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Shartnoma: ${customer.contractId}', style: const TextStyle(fontSize: 11, color: muted)),
              const SizedBox(height: 13),
              const Text('TO‘LOV SUMMASI', style: TextStyle(fontSize: 9, color: muted, fontWeight: FontWeight.w800, letterSpacing: 1)),
              const SizedBox(height: 3),
              Text(money(amount), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              _ReceiptLine(label: 'Sana va vaqt', value: receivedAt),
              _ReceiptLine(label: 'To‘lov identifikatori', value: paymentId),
              _ReceiptLine(label: 'Amaliyot identifikatori', value: operationId),
              if ((receipt['note'] ?? '').toString().trim().isNotEmpty)
                _ReceiptLine(label: 'Izoh', value: receipt['note'].toString()),
              if (offline)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Bu mahalliy vaqtinchalik chek. Internetga ulangach, ilova to‘lovni avtomatik yuboradi. Keyin serverdagi holatini qayta tekshiring.',
                    style: TextStyle(fontSize: 10, color: Color(0xFF815B16)),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: receiptText));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Chek matni nusxalandi.')),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text('Nusxalash'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Yopish'),
          ),
        ],
      ),
    );
  }

  Future<void> showPromise(Customer customer) async {
    if (!widget.controller.online) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('To‘lov va’dasini yuborish uchun internet kerak.')));
      return;
    }
    final note = TextEditingController();
    DateTime dueDate = DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          title: const Text('To‘lov va’dasi', style: TextStyle(fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: dueDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setInner(() => dueDate = picked);
                },
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(dateUz(dueDate.toIso8601String())),
              ),
              const SizedBox(height: 10),
              TextField(controller: note, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Kelishuv izohi', hintText: 'Qaysi kuni va qancha to‘laydi?')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Saqlash')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) {
      note.dispose();
      return;
    }
    try {
      if (note.text.trim().length < 3) throw Exception('Kelishuv izohini kiriting.');
      await widget.controller.createPromise(customer, dueDate, note.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('To‘lov va’dasi saqlandi.')));
      reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      note.dispose();
    }
  }

  Future<void> showContactEditor(Customer customer) async {
    if (!widget.controller.online) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kontakt ma’lumotini yangilash uchun internet kerak.')));
      return;
    }
    final address = TextEditingController(text: customer.address ?? '');
    final phones = TextEditingController(text: customer.phoneNumbers.join(', '));
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kontakt ma’lumotlari', style: TextStyle(fontWeight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: phones, decoration: const InputDecoration(labelText: 'Telefonlar', hintText: '+998 90 123 45 67'), maxLines: 2),
          const SizedBox(height: 10),
          TextField(controller: address, decoration: const InputDecoration(labelText: 'Manzil'), maxLines: 3),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Saqlash')),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        final normalizedPhones = phones.text.split(RegExp(r'[,;\n]')).map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
        await widget.controller.updateCustomerContact(customer, address.text.trim(), normalizedPhones);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kontakt ma’lumotlari yangilandi.')));
          reload();
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    }
    address.dispose();
    phones.dispose();
  }

  Future<void> completePromise(String id) async {
    try {
      await widget.controller.completePromise(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Va’da bajarildi deb belgilandi.')));
      reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Mijoz kartasi'),
          actions: [
            IconButton(
              tooltip: 'Ma’lumotlarni yangilash',
              onPressed: _loading ? null : reload,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: Builder(
          builder: (context) {
            final customer = _customer;
            if (customer == null) {
              if (_loading) {
                return const Center(child: CircularProgressIndicator());
              }
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_search_rounded,
                        size: 42,
                        color: muted,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Mijoz kartasini ochib bo‘lmadi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _loadError ?? 'Mijoz ma’lumoti topilmadi.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: reload,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Qayta urinish'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('Mijozlar ro‘yxatiga qaytish'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final history = _history;
            final paymentRows = _paymentRows;
            final promiseRows = _promiseRows;
            final warnings = <String>[
              ..._warnings,
              if (_loadError != null)
                'Serverdan yangilashda xatolik: $_loadError',
            ];
            final offline = _offline;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
              children: [
                if (_loading)
                  const LinearProgressIndicator(minHeight: 2),
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF172554), Color(0xFF4338CA), Color(0xFF0F766E)]),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [BoxShadow(color: Color(0x334338CA), blurRadius: 22, offset: Offset(0, 10))],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.verified_user_rounded, color: Color(0xFFBAE6FD), size: 15),
                      const SizedBox(width: 7),
                      const Text('MIJOZ PROFILI', style: TextStyle(color: Color(0xFFBAE6FD), fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w900)),
                      const Spacer(),
                      Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(20)), child: Text(customer.isActive ? 'FAOL' : 'FAOL EMAS', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800))),
                    ]),
                    const SizedBox(height: 10),
                    Text(customer.contractId, style: const TextStyle(color: Color(0xFFDDEAFE), fontSize: 11, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 7),
                    Text(customer.customerName, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 15),
                    const Text('JORIY QARZ', style: TextStyle(color: Color(0xFFB9C0C8), fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(money(customer.currentDebt), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    if (offline) ...[
                      const SizedBox(height: 10),
                      const Text('OFFLINE · Serverdagi yangilanishlar bilan tekshirilmagan', style: TextStyle(color: Color(0xFFFFD989), fontSize: 10)),
                    ],
                  ]),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _ActionButton(
                    icon: _savingPayment ? Icons.hourglass_top_rounded : Icons.payments_outlined,
                    label: _savingPayment ? 'Saqlanmoqda...' : 'To‘lov kiritish',
                    onTap: _savingPayment ? null : () => showPayment(customer),
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: _ActionButton(icon: Icons.event_note_outlined, label: 'Va’da yozish', onTap: () => showPromise(customer))),
                ]),
                const SizedBox(height: 9),
                OutlinedButton.icon(
                  onPressed: () => showContactEditor(customer),
                  icon: const Icon(Icons.edit_location_alt_outlined),
                  label: const Text('Telefon va manzilni tahrirlash'),
                ),
                if (warnings.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8E8),
                      border: Border.all(color: const Color(0xFFEAD7A6)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Mijoz kartasi ochildi, lekin ayrim tarix bo‘limlari yuklanmadi: ' +
                          warnings.join(', ') +
                          '. Sahifani yangilab qayta tekshiring.',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF765313)),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                const _SectionTitle('Mijoz haqida'),
                const SizedBox(height: 8),
                _InfoCard(items: [
                  ('Shartnoma kodi', customer.contractId),
                  ('Mijozning F.I.Sh.', customer.customerName),
                  ('Mijoz kategoriyasi', customer.category),
                  ('Shartnoma sanasi', dateUz(customer.contractDate)),
                  ('Mahsulotlar', customer.products),
                  ('Kechiktirilgan oylar', customer.overdueMonths),
                  ('Grafik bo‘yicha qarz', customer.scheduleDebt == null ? null : money(customer.scheduleDebt)),
                  ('Joriy jami qarz', money(customer.currentDebt)),
                  ('Oylik to‘lov miqdori', customer.monthlyPayment == null ? null : money(customer.monthlyPayment)),
                  ('Mas’ul yig‘uvchi', customer.assignedEmployeeName),
                  ('Telefon raqamlari', customer.phoneNumbers.isEmpty ? null : customer.phoneNumbers.join(', ')),
                  ('To‘liq manzil', customer.address),
                  ('Portfel izohi', customer.sourceLastNote),
                  ('Avvalgi portfel qarzi', customer.lastPortfolioDebt == null ? null : money(customer.lastPortfolioDebt)),
                  ('Oxirgi portfel yangilanishi', dateTimeUz(customer.lastPortfolioImportedAt)),
                  ('Kartochka oxirgi o‘zgargan vaqt', dateTimeUz(customer.updatedAt)),
                  ('Mijoz holati', customer.isActive ? 'Faol' : 'Faol emas'),
                ]),
                const SizedBox(height: 20),
                const _SectionTitle('To‘lovlar tarixi'),
                const SizedBox(height: 8),
                if (paymentRows.isEmpty) const _EmptyCard(text: 'To‘lovlar tarixi topilmadi.')
                else
                  ...paymentRows.map((row) => _HistoryCard(
                        title: money(_safeNumber(row['amount'])),
                        subtitle: dateTimeUz(row['received_at']) + ' · ' + _paymentStatus(row['status']),
                        note: row['note']?.toString(),
                      )),
                const SizedBox(height: 20),
                const _SectionTitle('Qarz o‘zgarishlari'),
                const SizedBox(height: 8),
                if (history.isEmpty) const _EmptyCard(text: 'Qarz tarixi serverda mavjud emas yoki offline rejimdasiz.')
                else
                  ...history.map((row) => _HistoryCard(
                        title: 'Yangi qarz: ' + money(_safeNumber(row['new_debt'])),
                        subtitle: dateTimeUz(row['recorded_at']) + ' · Farq: ' + money(_safeNumber(row['delta'])),
                        note: 'Avvalgi qarz: ' + money(_safeNumber(row['previous_debt'])),
                      )),
                const SizedBox(height: 20),
                const _SectionTitle('To‘lov va’dalari'),
                const SizedBox(height: 8),
                if (promiseRows.isEmpty) const _EmptyCard(text: 'Hali to‘lov va’dasi kiritilmagan.')
                else
                  ...promiseRows.map((row) => _PromiseCard(
                        row: row,
                        onComplete: row['status'] == 'pending' && widget.controller.online
                            ? () => completePromise(row['id'].toString())
                            : null,
                      )),
              ],
            );
          },
        ),
      );

  String _paymentStatus(dynamic status) {
    switch (status?.toString()) {
      case 'collected': return 'Xodimda';
      case 'handed_over': return 'Kassaga topshirilgan';
      case 'reversed': return 'Bekor qilingan';
      case 'pending_sync': return 'Internet orqali yuborish kutilmoqda';
      default: return status?.toString() ?? '—';
    }
  }
}


class _ReceiptLine extends StatelessWidget {
  const _ReceiptLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 10, color: muted))),
          const SizedBox(width: 10),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
          ),
        ]),
      );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 17),
        label: Text(label, style: const TextStyle(fontSize: 11)),
        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(40, 48)),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800));
}

IconData _infoIcon(int index) {
  const icons = [Icons.confirmation_number_outlined, Icons.person_outline_rounded, Icons.category_outlined, Icons.event_outlined, Icons.shopping_bag_outlined, Icons.hourglass_bottom_rounded, Icons.account_balance_wallet_outlined, Icons.payments_outlined, Icons.calendar_month_outlined, Icons.badge_outlined, Icons.phone_outlined, Icons.location_on_outlined, Icons.notes_rounded, Icons.history_rounded, Icons.cloud_sync_outlined, Icons.update_rounded, Icons.toggle_on_outlined];
  return icons[index % icons.length];
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.items});
  final List<(String, String?)> items;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE4E8F4)), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x0D172554), blurRadius: 16, offset: Offset(0, 5))]),
        child: Column(children: items.asMap().entries.map((entry) {
          final item = entry.value;
          final value = (item.$2 == null || item.$2!.trim().isEmpty || item.$2 == '—')
              ? '—'
              : item.$2!;
          const palette = [Color(0xFF4F46E5), Color(0xFF0891B2), Color(0xFF059669), Color(0xFFD97706), Color(0xFFDB2777)];
          final accent = palette[entry.key % palette.length];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 29, height: 29, decoration: BoxDecoration(color: accent.withValues(alpha: .10), borderRadius: BorderRadius.circular(9)), child: Icon(_infoIcon(entry.key), size: 15, color: accent)),
              const SizedBox(width: 10),
              Expanded(flex: 5, child: Padding(padding: const EdgeInsets.only(top: 5), child: Text(item.$1, style: const TextStyle(fontSize: 11, color: Color(0xFF667085), fontWeight: FontWeight.w600)))),
              const SizedBox(width: 8),
              Expanded(flex: 6, child: Padding(padding: const EdgeInsets.only(top: 5), child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontSize: 11, color: Color(0xFF172033), fontWeight: FontWeight.w800)))),
            ]),
          );
        }).toList()),
      );
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.title, required this.subtitle, this.note});
  final String title;
  final String subtitle;
  final String? note;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 10, color: muted)),
          if ((note ?? '').isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(note!, style: const TextStyle(fontSize: 10, color: Color(0xFF505861))),
          ],
        ]),
      );
}

class _PromiseCard extends StatelessWidget {
  const _PromiseCard({required this.row, this.onComplete});
  final JsonMap row;
  final VoidCallback? onComplete;
  @override
  Widget build(BuildContext context) {
    final status = row['status']?.toString() ?? '';
    final label = status == 'completed' ? 'Bajarildi' : status == 'cancelled' ? 'Bekor qilingan' : 'Kutilmoqda';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(dateUz(row['due_date']), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: status == 'completed' ? const Color(0xFF146C43) : const Color(0xFF9A6700))),
        ]),
        const SizedBox(height: 6),
        Text(row['note']?.toString() ?? '', style: const TextStyle(fontSize: 11, color: muted)),
        if (onComplete != null) ...[
          const SizedBox(height: 9),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: onComplete, icon: const Icon(Icons.check_circle_outline_rounded, size: 16), label: const Text('Va’da bajarildi'))),
        ],
      ]),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: muted)),
      );
}
