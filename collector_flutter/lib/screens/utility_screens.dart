import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/models.dart';
import '../main.dart';
import 'customer_detail_screen.dart';

class PaymentsPage extends StatefulWidget {
  const PaymentsPage({super.key, required this.controller});
  final AppController controller;
  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> {
  String filter = 'all';

  @override
  Widget build(BuildContext context) {
    final rows = widget.controller.payments.where((row) {
      if (filter == 'all') return true;
      return row['status']?.toString() == filter;
    }).toList();
    final total = rows.where((r) => r['status'] != 'reversed').fold<double>(0, (sum, r) => sum + ((r['amount'] as num?)?.toDouble() ?? 0));
    return RefreshIndicator(
      color: ink,
      onRefresh: widget.controller.refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 25),
        children: [
          _SummaryBox(title: 'Tanlangan to‘lovlar jami', value: money(total), subtitle: rows.length.toString() + ' ta yozuv'),
          const SizedBox(height: 16),
          Wrap(spacing: 7, children: [
            _FilterChip(label: 'Barchasi', selected: filter == 'all', onTap: () => setState(() => filter = 'all')),
            _FilterChip(label: 'Xodimda', selected: filter == 'collected', onTap: () => setState(() => filter = 'collected')),
            _FilterChip(label: 'Topshirilgan', selected: filter == 'handed_over', onTap: () => setState(() => filter = 'handed_over')),
            _FilterChip(label: 'Bekor qilingan', selected: filter == 'reversed', onTap: () => setState(() => filter = 'reversed')),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            const Expanded(child: Text('To‘lovlar tarixi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            Text(rows.length.toString() + ' ta', style: const TextStyle(fontSize: 11, color: muted)),
          ]),
          const SizedBox(height: 9),
          if (rows.isEmpty)
            const _EmptyBlock(text: 'Hozircha to‘lov topilmadi.')
          else
            ...rows.map((row) => _PaymentTile(row: row)),
        ],
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.row});
  final JsonMap row;
  @override
  Widget build(BuildContext context) {
    final status = row['status']?.toString() ?? '';
    final statusText = status == 'collected' ? 'Xodimda' : status == 'handed_over' ? 'Kassaga topshirilgan' : status == 'reversed' ? 'Bekor qilingan' : status;
    final statusColor = status == 'reversed' ? const Color(0xFFB42318) : status == 'collected' ? const Color(0xFF9A6700) : const Color(0xFF146C43);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(row['contract_id']?.toString() ?? '—', style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w700))),
          Text(statusText, style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 6),
        Text(money((row['amount'] as num?)?.toDouble()), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(dateTimeUz(row['received_at']), style: const TextStyle(fontSize: 10, color: muted)),
        if ((row['note'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(row['note'].toString(), style: const TextStyle(fontSize: 11, color: Color(0xFF555D66))),
        ],
      ]),
    );
  }
}

class CashHandoverPage extends StatefulWidget {
  const CashHandoverPage({super.key, required this.controller});
  final AppController controller;
  @override
  State<CashHandoverPage> createState() => _CashHandoverPageState();
}

class _CashHandoverPageState extends State<CashHandoverPage> {
  final Set<String> selected = {};
  bool submitting = false;
  final note = TextEditingController();

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final payments = widget.controller.unhandedPayments;
    final selectedRows = payments.where((p) => selected.contains(p['id']?.toString())).toList();
    final total = selectedRows.fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));
    return RefreshIndicator(
      color: ink,
      onRefresh: () async {
        selected.clear();
        await widget.controller.refreshAll();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          _SummaryBox(title: 'Kassaga topshirilmagan', value: payments.length.toString() + ' ta to‘lov', subtitle: 'Faqat siz qayd qilgan va hali topshirilmagan to‘lovlar'),
          const SizedBox(height: 17),
          const Text('Topshirish uchun tanlang', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 9),
          if (payments.isEmpty)
            const _EmptyBlock(text: 'Topshirish uchun to‘lov mavjud emas.')
          else
            ...payments.map((p) {
              final id = p['id'].toString();
              final amount = (p['amount'] as num?)?.toDouble() ?? 0;
              return CheckboxListTile(
                value: selected.contains(id),
                onChanged: (value) => setState(() {
                  if (value == true) {
                    selected.add(id);
                  } else {
                    selected.remove(id);
                  }
                }),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                tileColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: line)),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(p['contract_id']?.toString() ?? '—', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                subtitle: Text(dateTimeUz(p['received_at']), style: const TextStyle(fontSize: 10)),
                secondary: Text(money(amount), textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              );
            }),
          if (payments.isNotEmpty) ...[
            const SizedBox(height: 12),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'Topshirish izohi (ixtiyoriy)')),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                const Expanded(child: Text('Tanlangan jami', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                Text(money(total), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ]),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: selected.isEmpty || submitting || !widget.controller.online
                  ? null
                  : () async {
                      setState(() => submitting = true);
                      try {
                        await widget.controller.submitCashHandover(selected.toList(), note.text);
                        selected.clear();
                        note.clear();
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kassaga topshirish so‘rovi yuborildi.')));
                      } catch (e) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
                      } finally {
                        if (mounted) setState(() => submitting = false);
                      }
                    },
              icon: const Icon(Icons.send_rounded),
              label: Text(submitting ? 'Yuborilmoqda…' : 'Tanlangan to‘lovlarni topshirish'),
            ),
            if (!widget.controller.online)
              const Padding(padding: EdgeInsets.only(top: 7), child: Text('Kassaga topshirish serverda tasdiqlanishi uchun internet kerak.', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: muted))),
          ],
          const SizedBox(height: 22),
          const Text('Topshirishlar tarixi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 9),
          if (widget.controller.handovers.isEmpty)
            const _EmptyBlock(text: 'Topshirish tarixi bo‘sh.')
          else
            ...widget.controller.handovers.map((h) => _HandoverTile(row: h)),
        ],
      ),
    );
  }
}

class _HandoverTile extends StatelessWidget {
  const _HandoverTile({required this.row});
  final JsonMap row;
  @override
  Widget build(BuildContext context) {
    final status = row['status']?.toString() ?? '';
    final label = status == 'pending' ? 'Kutilmoqda' : status == 'accepted' ? 'Qabul qilindi' : status == 'difference' ? 'Farq aniqlandi' : status;
    final color = status == 'accepted' ? const Color(0xFF146C43) : status == 'difference' ? const Color(0xFFB42318) : const Color(0xFF9A6700);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(dateUz(row['handover_date']), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
          Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text('Kutilgan: ' + money((row['amount_expected'] as num?)?.toDouble()), style: const TextStyle(fontSize: 11, color: muted))),
          Text('Qabul: ' + money((row['amount_received'] as num?)?.toDouble()), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
        if ((row['note'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(row['note'].toString(), style: const TextStyle(fontSize: 10, color: muted))),
      ]),
    );
  }
}

class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final rows = controller.notifications;
    final unread = rows.where((r) => r['read_at'] == null).length;
    final overdue = rows.where((r) {
      final date = DateTime.tryParse(r['due_date']?.toString() ?? '');
      return date != null && date.isBefore(DateTime.now()) && r['completed_at'] == null;
    }).length;
    return RefreshIndicator(
      color: ink,
      onRefresh: controller.refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
        children: [
          Row(children: [
            Expanded(child: _MiniMetric(title: 'O‘qilmagan', value: unread.toString())),
            const SizedBox(width: 9),
            Expanded(child: _MiniMetric(title: 'Kechikkan va’dalar', value: overdue.toString())),
            const SizedBox(width: 9),
            Expanded(child: _MiniMetric(title: 'Jami eslatma', value: rows.length.toString())),
          ]),
          const SizedBox(height: 17),
          const Text('To‘lov eslatmalari', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 9),
          if (rows.isEmpty)
            const _EmptyBlock(text: 'Hozircha to‘lov eslatmalari yo‘q.')
          else
            ...rows.map((row) => _ReminderTile(
                  row: row,
                  onOpen: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerDetailScreen(controller: controller, contractId: row['contract_id'].toString()))),
                  onRead: row['read_at'] == null
                      ? () async {
                          try {
                            await controller.markNotificationRead(row['id'].toString());
                          } catch (e) {
                            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
                          }
                        }
                      : null,
                  onComplete: row['completed_at'] == null
                      ? () async {
                          try {
                            await controller.completePromise(row['promise_id'].toString());
                          } catch (e) {
                            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
                          }
                        }
                      : null,
                )),
        ],
      ),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({required this.row, required this.onOpen, this.onRead, this.onComplete});
  final JsonMap row;
  final VoidCallback onOpen;
  final VoidCallback? onRead;
  final VoidCallback? onComplete;
  @override
  Widget build(BuildContext context) {
    final due = DateTime.tryParse(row['due_date']?.toString() ?? '');
    final isOverdue = due != null && due.isBefore(DateTime.now()) && row['completed_at'] == null;
    final completed = row['completed_at'] != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(dateTimeUz(row['created_at']), style: const TextStyle(fontSize: 10, color: muted))),
          Text(completed ? 'Bajarildi' : isOverdue ? 'Kechikkan' : 'Kutilmoqda',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: completed ? const Color(0xFF146C43) : isOverdue ? const Color(0xFFB42318) : const Color(0xFF9A6700))),
        ]),
        const SizedBox(height: 7),
        Text(row['customer_name']?.toString() ?? 'Mijoz', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(row['contract_id']?.toString() ?? '', style: const TextStyle(fontSize: 10, color: muted)),
        const SizedBox(height: 7),
        Text(row['message']?.toString() ?? '', style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        Text('Va’da sanasi: ' + dateUz(row['due_date']), style: const TextStyle(fontSize: 10, color: muted)),
        const SizedBox(height: 9),
        Wrap(spacing: 7, runSpacing: 6, children: [
          OutlinedButton.icon(onPressed: onOpen, icon: const Icon(Icons.person_outline_rounded, size: 15), label: const Text('Mijoz', style: TextStyle(fontSize: 10))),
          if (onRead != null) OutlinedButton.icon(onPressed: onRead, icon: const Icon(Icons.done_rounded, size: 15), label: const Text('O‘qildi', style: TextStyle(fontSize: 10))),
          if (onComplete != null) FilledButton.tonalIcon(onPressed: onComplete, icon: const Icon(Icons.check_circle_outline_rounded, size: 15), label: const Text('Bajarildi', style: TextStyle(fontSize: 10))),
        ]),
      ]),
    );
  }
}

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({required this.title, required this.value, required this.subtitle});
  final String title;
  final String value;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(17)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Color(0xFFCFD3D8), fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(color: Color(0xFFCFD3D8), fontSize: 10)),
        ]),
      );
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.title, required this.value});
  final String title;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 9, color: muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
        ]),
      );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: ink,
        backgroundColor: Colors.white,
        side: BorderSide(color: selected ? ink : line),
        labelStyle: TextStyle(color: selected ? Colors.white : ink, fontSize: 10, fontWeight: FontWeight.w700),
        showCheckmark: false,
      );
}

class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(14)),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: muted)),
      );
}
