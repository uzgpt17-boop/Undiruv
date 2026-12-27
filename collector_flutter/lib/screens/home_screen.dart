import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/models.dart';
import '../main.dart';
import 'customer_detail_screen.dart';
import 'utility_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int index = 0;
  final titles = const ['Bugun', 'Mijozlar', 'To‘lovlar', 'Kassa topshirish', 'Eslatmalar'];

  void showProfile() {
    final p = widget.controller.profile;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(p?.fullName ?? 'Yig‘uvchi', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('@' + (p?.loginName ?? '') + ' · Yig‘uvchi', style: const TextStyle(color: muted, fontSize: 12)),
              const SizedBox(height: 18),
              Text(widget.controller.online ? 'ONLINE · Internet mavjud' : 'OFFLINE · Mahalliy portfel', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 7),
              Text('Sinxronlash navbati: ' + widget.controller.pendingCount.toString(), style: const TextStyle(fontSize: 12, color: muted)),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(sheetContext);
                  await widget.controller.refreshAll();
                },
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Ma’lumotlarni yangilash'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF991B1B)),
                onPressed: () async {
                  Navigator.pop(sheetContext);
                  await widget.controller.signOut();
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Tizimdan chiqish'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void showSyncQueue() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SyncQueueSheet(controller: widget.controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      CollectorDashboardPage(controller: widget.controller),
      CustomersPage(controller: widget.controller),
      PaymentsPage(controller: widget.controller),
      CashHandoverPage(controller: widget.controller),
      RemindersPage(controller: widget.controller),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titles[index]),
            Text(widget.controller.profile?.fullName ?? '', style: const TextStyle(fontSize: 10, color: muted, fontWeight: FontWeight.w500)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sinxronlash holati',
            onPressed: showSyncQueue,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(widget.controller.online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined),
                if (widget.controller.pendingCount > 0)
                  Positioned(right: -4, top: -4, child: Container(width: 9, height: 9, decoration: const BoxDecoration(color: Color(0xFFB42318), shape: BoxShape.circle))),
              ],
            ),
          ),
          IconButton(onPressed: showProfile, icon: const Icon(Icons.account_circle_outlined)),
          const SizedBox(width: 5),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 3, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: widget.controller.online ? const Color(0xFFEAF6EF) : const Color(0xFFFFF5D9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(widget.controller.online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined, size: 16, color: widget.controller.online ? const Color(0xFF146C43) : const Color(0xFF9A6700)),
                const SizedBox(width: 8),
                Expanded(child: Text(widget.controller.online ? 'ONLINE · Sinxronlash faol' : 'OFFLINE · Saqlangan portfel ishlayapti', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: widget.controller.online ? const Color(0xFF146C43) : const Color(0xFF9A6700)))),
                if (widget.controller.pendingCount > 0)
                  Text(widget.controller.pendingCount.toString() + ' navbatda', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          if (widget.controller.busy) const LinearProgressIndicator(minHeight: 2, color: ink, backgroundColor: line),
          Expanded(child: IndexedStack(index: index, children: pages)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 72,
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), selectedIcon: Icon(Icons.space_dashboard_rounded), label: 'Bugun'),
          NavigationDestination(icon: Icon(Icons.people_alt_outlined), selectedIcon: Icon(Icons.people_alt_rounded), label: 'Mijozlar'),
          NavigationDestination(icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments_rounded), label: 'To‘lovlar'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet_rounded), label: 'Kassa'),
          NavigationDestination(icon: Icon(Icons.notifications_none_rounded), selectedIcon: Icon(Icons.notifications_rounded), label: 'Eslatmalar'),
        ],
      ),
    );
  }
}


class CollectorDashboardPage extends StatelessWidget {
  const CollectorDashboardPage({super.key, required this.controller});
  final AppController controller;

  double _amount(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().replaceAll(',', '.') ?? '') ?? 0;
  }

  DateTime? _localDate(dynamic value) => DateTime.tryParse(value?.toString() ?? '')?.toLocal();

  bool _sameDay(DateTime? value, DateTime day) =>
      value != null && value.year == day.year && value.month == day.month && value.day == day.day;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final monthStart = DateTime(now.year, now.month, 1);
          final monthRows = controller.monthPayments.isNotEmpty
              ? controller.monthPayments
              : controller.payments.where((row) {
                  final date = _localDate(row['received_at']);
                  return date != null && !date.isBefore(monthStart);
                }).toList();
          final todayRows = controller.payments.where((row) =>
              row['status'] != 'reversed' && _sameDay(_localDate(row['received_at']), today)).toList();
          final todayCollected = todayRows.fold<double>(0, (sum, row) => sum + _amount(row['amount']));
          final monthCollected = monthRows.where((row) => row['status'] != 'reversed')
              .fold<double>(0, (sum, row) => sum + _amount(row['amount']));
          final totalDebt = controller.customers.fold<double>(0, (sum, customer) => sum + customer.currentDebt);
          final duePromises = controller.promises.where((row) {
            if (row['status'] != 'pending') return false;
            final date = DateTime.tryParse(row['due_date']?.toString() ?? '');
            return date != null && !date.isAfter(today);
          }).toList();
          final todayKey = today.toIso8601String().split('T').first;
          final plan = controller.dailyPlans.where((row) => row['plan_date']?.toString() == todayKey)
              .fold<double>(0, (sum, row) => sum + _amount(row['target_amount']));
          final monthPlan = controller.dailyPlans.fold<double>(0, (sum, row) => sum + _amount(row['target_amount']));
          final progress = plan > 0 ? (todayCollected / plan).clamp(0.0, 1.0) : 0.0;
          final pendingPayments = controller.payments.where((row) => row['status'] == 'pending_sync').length;
          final tasks = controller.todayTasks;
          final customerByContract = {for (final customer in controller.customers) customer.contractId: customer};
          final weekTotals = List<double>.generate(7, (index) {
            final day = today.subtract(Duration(days: 6 - index));
            return controller.payments.where((row) =>
              row['status'] != 'reversed' && _sameDay(_localDate(row['received_at']), day))
                .fold<double>(0, (sum, row) => sum + _amount(row['amount']));
          });
          var maxWeek = 1.0;
          for (final value in weekTotals) {
            if (value > maxWeek) maxWeek = value;
          }

          return RefreshIndicator(
            color: ink,
            onRefresh: controller.refreshAll,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF092A1B), Color(0xFF14532D), Color(0xFF1F2937)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('BUGUNGI NATIJA', style: TextStyle(color: Color(0xFFB7E4C7), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                    const SizedBox(height: 9),
                    Text(money(todayCollected), style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 5),
                    Text('\${todayRows.length} ta to‘lov · \${controller.online ? 'Online' : 'Offline rejim'}',
                      style: const TextStyle(color: Color(0xFFD1D5DB), fontSize: 11)),
                    const SizedBox(height: 16),
                    Row(children: [
                      const Expanded(child: Text('Kunlik reja bajarilishi', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))),
                      Text(plan > 0 ? '\${(progress * 100).toStringAsFixed(1)}%' : 'Reja kiritilmagan',
                        style: const TextStyle(color: Color(0xFFDCFCE7), fontSize: 11, fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: Colors.white.withValues(alpha: .16),
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF86EFAC)),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(plan > 0 ? 'Reja: \${money(plan)} · Qolgan: \${money((plan - todayCollected).clamp(0, double.infinity))}' :
                      'Kunlik reja administrator tomonidan belgilanmagan.',
                      style: const TextStyle(color: Color(0xFFD1D5DB), fontSize: 10)),
                  ]),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _MetricCard(title: 'Jami qarzdorlik', value: money(totalDebt), icon: Icons.account_balance_wallet_outlined, small: true)),
                  const SizedBox(width: 9),
                  Expanded(child: _MetricCard(title: 'Oylik tushum', value: money(monthCollected), icon: Icons.calendar_month_outlined, small: true)),
                ]),
                const SizedBox(height: 9),
                Row(children: [
                  Expanded(child: _MetricCard(title: 'Bugungi vazifalar', value: tasks.length.toString(), icon: Icons.assignment_outlined)),
                  const SizedBox(width: 9),
                  Expanded(child: _MetricCard(title: 'Muddati kelgan va’dalar', value: duePromises.length.toString(), icon: Icons.event_busy_outlined)),
                ]),
                const SizedBox(height: 9),
                Row(children: [
                  Expanded(child: _MetricCard(title: 'Sinxronlash kutilmoqda', value: pendingPayments.toString(), icon: Icons.cloud_upload_outlined)),
                  const SizedBox(width: 9),
                  Expanded(child: _MetricCard(title: 'Oylik reja', value: monthPlan > 0 ? money(monthPlan) : 'Belgilanmagan', icon: Icons.flag_outlined, small: true)),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  const Expanded(child: Text('Oxirgi 7 kun', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  Text(money(weekTotals.fold<double>(0, (sum, value) => sum + value)),
                    style: const TextStyle(fontSize: 10, color: muted, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 15, 12, 10),
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(7, (index) {
                      final day = today.subtract(Duration(days: 6 - index));
                      final value = weekTotals[index];
                      return Expanded(child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(value > 0 ? money(value) : '—', maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 8, color: muted, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 5),
                          Container(
                            height: 70 * (value / maxWeek).clamp(.035, 1.0),
                            decoration: BoxDecoration(
                              color: index == 6 ? const Color(0xFF15803D) : const Color(0xFF94A3B8),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(day.day.toString().padLeft(2, '0'), style: const TextStyle(fontSize: 9, color: muted)),
                        ]),
                      ));
                    }),
                  ),
                ),
                if (controller.dashboardDataWarning != null) ...[
                  const SizedBox(height: 12),
                  Container(padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(color: const Color(0xFFFFF7E6), borderRadius: BorderRadius.circular(12)),
                    child: Text(controller.dashboardDataWarning!, style: const TextStyle(fontSize: 10, color: Color(0xFF815B16)))),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  const Expanded(child: Text('Bugungi vazifalar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  Text('\${tasks.length} ta', style: const TextStyle(fontSize: 10, color: muted)),
                ]),
                const SizedBox(height: 9),
                if (tasks.isEmpty)
                  const _EmptyState(icon: Icons.task_alt_rounded, title: 'Bugungi vazifa topilmadi', subtitle: 'Yangi vazifalar administrator tomonidan biriktirilganda shu yerda chiqadi.')
                else
                  ...tasks.take(8).map((task) {
                    final contract = task['contract_id']?.toString() ?? '';
                    final customer = customerByContract[contract];
                    final status = task['status']?.toString() ?? 'new';
                    final done = status == 'completed';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: customer == null ? null : () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => CustomerDetailScreen(controller: controller, contractId: contract, initialCustomer: customer),
                          )),
                          child: Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
                            child: Row(children: [
                              Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                color: done ? const Color(0xFF15803D) : const Color(0xFF9A6700), size: 20),
                              const SizedBox(width: 10),
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(customer?.customerName ?? contract, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 3),
                                Text('\${contract.isEmpty ? 'Shartnoma ko‘rsatilmagan' : contract} · \${task['priority'] ?? 'normal'} ustuvorlik',
                                  style: const TextStyle(fontSize: 10, color: muted)),
                                if ((task['expected_amount'] != null) && _amount(task['expected_amount']) > 0)
                                  Text('Kutilayotgan tushum: \${money(_amount(task['expected_amount']))}',
                                    style: const TextStyle(fontSize: 10, color: Color(0xFF166534), fontWeight: FontWeight.w700)),
                              ])),
                              const Icon(Icons.chevron_right_rounded, color: muted),
                            ]),
                          ),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 14),
                Row(children: [
                  const Expanded(child: Text('Keyingi ishlar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  Text('\${duePromises.length} ta muddati kelgan', style: const TextStyle(fontSize: 10, color: muted)),
                ]),
                const SizedBox(height: 8),
                if (duePromises.isEmpty)
                  const _EmptyState(icon: Icons.event_available_outlined, title: 'Muddati kelgan va’da yo‘q', subtitle: 'Yangi to‘lov va’dalari shu yerda nazorat qilinadi.')
                else
                  ...duePromises.take(5).map((promise) {
                    final contract = promise['contract_id']?.toString() ?? '';
                    final customer = customerByContract[contract];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      tileColor: Colors.white,
                      shape: RoundedRectangleBorder(side: const BorderSide(color: line), borderRadius: BorderRadius.circular(13)),
                      title: Text(customer?.customerName ?? contract, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                      subtitle: Text('Muddat: \${promise['due_date'] ?? '—'} · \${promise['note'] ?? ''}',
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: muted)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: customer == null ? null : () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => CustomerDetailScreen(controller: controller, contractId: contract, initialCustomer: customer),
                      )),
                    );
                  }),
              ],
            ),
          );
        },
      );
}

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, required this.controller});
  final AppController controller;
  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  final search = TextEditingController();
  String? category;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.controller.customers.where((c) {
      final q = search.text.trim().toLowerCase();
      final categoryMatch = category == null || c.category == category;
      if (!categoryMatch) return false;
      return q.isEmpty || [c.contractId, c.customerName, c.address ?? '', ...c.phoneNumbers].join(' ').toLowerCase().contains(q);
    }).toList();
    final debt = widget.controller.customers.fold<double>(0, (sum, c) => sum + c.currentDebt);
    final categories = widget.controller.categories;
    return RefreshIndicator(
      color: ink,
      onRefresh: widget.controller.refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 26),
        children: [
          Row(children: [
            Expanded(child: _MetricCard(title: 'Biriktirilgan mijozlar', value: widget.controller.customers.length.toString(), icon: Icons.people_alt_outlined)),
            const SizedBox(width: 10),
            Expanded(child: _MetricCard(title: 'Jami qarzdorlik', value: money(debt), icon: Icons.account_balance_wallet_outlined, small: true)),
          ]),
          const SizedBox(height: 17),
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Ism, shartnoma, telefon yoki manzil',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: search.text.isEmpty ? null : IconButton(onPressed: () { search.clear(); setState(() {}); }, icon: const Icon(Icons.close_rounded)),
            ),
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _CategoryChip(label: 'Barchasi', selected: category == null, onTap: () => setState(() => category = null)),
                  ...categories.map((x) => _CategoryChip(label: x, selected: category == x, onTap: () => setState(() => category = x))),
                ],
              ),
            ),
          ],
          const SizedBox(height: 17),
          Row(children: [
            const Expanded(child: Text('Mijozlar ro‘yxati', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            Text(rows.length.toString() + ' ta', style: const TextStyle(fontSize: 11, color: muted)),
          ]),
          const SizedBox(height: 10),
          if (rows.isEmpty)
            const _EmptyState(icon: Icons.person_search_rounded, title: 'Mijoz topilmadi', subtitle: 'Qidiruv yoki kategoriya tanlovini tekshiring.')
          else
            ...rows.map((c) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _CustomerTile(
                    customer: c,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => CustomerDetailScreen(
                        controller: widget.controller,
                        contractId: c.contractId,
                        initialCustomer: c,
                      ),
                    )),
                  ),
                )),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.title, required this.value, required this.icon, this.small = false});
  final String title;
  final String value;
  final IconData icon;
  final bool small;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(17)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: muted),
          const SizedBox(height: 11),
          Text(title, style: const TextStyle(fontSize: 10, color: muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(fontSize: small ? 15 : 23, fontWeight: FontWeight.w900))),
        ]),
      );
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({required this.customer, required this.onTap});
  final Customer customer;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(border: Border.all(color: line), borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(customer.contractId, style: const TextStyle(fontSize: 10, color: muted, fontWeight: FontWeight.w700))),
                if ((customer.category ?? '').isNotEmpty)
                  Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFF1F2F4), borderRadius: BorderRadius.circular(18)), child: Text(customer.category!, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 7),
              Text(customer.customerName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              if (customer.phoneNumbers.isNotEmpty) ...[
                const SizedBox(height: 8),
                _SmallInfo(icon: Icons.phone_outlined, value: customer.phoneNumbers.take(2).join(' · ')),
              ],
              if ((customer.address ?? '').isNotEmpty) ...[
                const SizedBox(height: 5),
                _SmallInfo(icon: Icons.location_on_outlined, value: customer.address!),
              ],
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.account_balance_wallet_outlined, size: 15, color: muted),
                const SizedBox(width: 6),
                const Text('Qoldiq qarz', style: TextStyle(fontSize: 11, color: muted)),
                const Spacer(),
                Text(money(customer.currentDebt), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right_rounded, size: 18, color: muted),
              ]),
            ]),
          ),
        ),
      );
}

class _SmallInfo extends StatelessWidget {
  const _SmallInfo({required this.icon, required this.value});
  final IconData icon;
  final String value;
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 14, color: muted),
        const SizedBox(width: 6),
        Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF626A73)))),
      ]);
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 7),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => onTap(),
          selectedColor: ink,
          backgroundColor: Colors.white,
          side: BorderSide(color: selected ? ink : line),
          labelStyle: TextStyle(color: selected ? Colors.white : ink, fontSize: 11, fontWeight: FontWeight.w700),
          showCheckmark: false,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Icon(icon, color: muted, size: 32),
          const SizedBox(height: 9),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: muted)),
        ]),
      );
}

class _SyncQueueSheet extends StatefulWidget {
  const _SyncQueueSheet({required this.controller});
  final AppController controller;
  @override
  State<_SyncQueueSheet> createState() => _SyncQueueSheetState();
}

class _SyncQueueSheetState extends State<_SyncQueueSheet> {
  late Future<List<OfflineOperation>> queue;
  @override
  void initState() {
    super.initState();
    queue = widget.controller.syncQueue;
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .78),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Expanded(child: Text('Sinxronlash navbati', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
            Text(widget.controller.online ? 'Internet mavjud. To‘lovlarni serverga yuborish mumkin.' : 'Internet qaytganda to‘lovlar avtomatik yuboriladi.', style: const TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 12),
            Flexible(
              child: FutureBuilder<List<OfflineOperation>>(
                future: queue,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  final rows = snapshot.data!;
                  if (rows.isEmpty) return const Padding(padding: EdgeInsets.all(22), child: Text('Navbat bo‘sh.', textAlign: TextAlign.center));
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (context, i) {
                      final op = rows[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(op.status == 'failed' ? Icons.error_outline_rounded : Icons.schedule_rounded, color: op.status == 'failed' ? const Color(0xFFB42318) : const Color(0xFF9A6700)),
                        title: Text((op.payload['contract_id'] ?? 'To‘lov').toString() + ' · ' + money((op.payload['amount'] as num?)?.toDouble()), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        subtitle: Text(op.status == 'failed' ? (op.lastError ?? 'Qayta yuborish kerak') : 'Yuborish kutilmoqda', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: !widget.controller.online || widget.controller.syncing
                  ? null
                  : () async {
                      await widget.controller.retryFailedOperations();
                      if (mounted) setState(() => queue = widget.controller.syncQueue);
                    },
              icon: const Icon(Icons.sync_rounded),
              label: const Text('Qayta sinxronlash'),
            ),
          ]),
        ),
      );
}
