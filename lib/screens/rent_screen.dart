import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../services/whatsapp_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class RentScreen extends StatefulWidget {
  const RentScreen({super.key});

  @override
  State<RentScreen> createState() => _RentScreenState();
}

class _RentScreenState extends State<RentScreen> {
  final _db = DatabaseHelper.instance;
  final _wa = WhatsAppService();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<List<BillRow>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _db.changes.addListener(_reload);
  }

  @override
  void dispose() {
    _db.changes.removeListener(_reload);
    super.dispose();
  }

  Future<List<BillRow>> _load() => _db.getBillRows(_month.month, _month.year);

  void _reload() {
    if (mounted) setState(() => _future = _load());
  }

  bool get _canForward {
    final now = DateTime.now();
    return _month.isBefore(DateTime(now.year, now.month));
  }

  void _shift(int d) => setState(() {
        _month = DateTime(_month.year, _month.month + d);
        _future = _load();
      });

  Future<void> _sendBill(BillRow row) async {
    final prev = await _db.getPreviousBalance(
        row.resident.id!, row.payment.billingMonth, row.payment.billingYear);
    final ok = await _wa.sendBillReminder(
      resident: row.resident,
      apartment: row.apartment,
      payment: row.payment,
      previousBalance: prev,
    );
    if (!mounted) return;
    snack(context,
        ok ? 'Opened WhatsApp with the bill ready to send' : 'Could not open WhatsApp. Check that it is installed.',
        error: !ok);
  }

  Future<void> _recordPayment(BillRow row) async {
    final res = await showModalBottomSheet<_PaymentInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _PaymentSheet(row: row),
    );
    if (res == null) return;
    await _db.recordPayment(
      paymentId: row.payment.id!,
      amount: res.amount,
      date: res.date,
      method: res.method,
    );
    if (mounted) snack(context, 'Payment of ${money(res.amount)} recorded');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rent')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: PeriodSwitcher(
            label: monthLabel(_month.month, _month.year),
            onPrev: () => _shift(-1),
            onNext: _canForward ? () => _shift(1) : null,
          ),
        ),
        Expanded(
          child: FutureBuilder<List<BillRow>>(
            future: _future,
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final rows = snap.data!;
              if (rows.isEmpty) {
                return const EmptyState(
                  icon: Icons.payments_outlined,
                  title: 'No bills this month',
                  message: 'Add a unit with a resident and their rent shows up here automatically.',
                );
              }
              final due = rows.fold(0.0, (s, r) => s + r.payment.amountDue);
              final paid = rows.fold(0.0, (s, r) => s + r.payment.amountPaid);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  AppCard(
                    child: Row(children: [
                      Expanded(child: _Stat('Collected', money(paid), AppColors.good)),
                      Expanded(child: _Stat('Still due', money((due - paid).clamp(0, double.infinity).toDouble()), AppColors.bad)),
                      Expanded(child: _Stat('Billed', money(due), AppColors.ink)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  for (final r in rows) ...[
                    _BillCard(
                      row: r,
                      onPay: () => _recordPayment(r),
                      onWhatsApp: () => _sendBill(r),
                      onReset: () => _db.resetPayment(r.payment.id!),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _Stat(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Column(children: [
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: TextStyle(fontWeight: FontWeight.w800, color: color))),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
      ]);
}

class _BillCard extends StatelessWidget {
  final BillRow row;
  final VoidCallback onPay, onWhatsApp, onReset;
  const _BillCard({required this.row, required this.onPay, required this.onWhatsApp, required this.onReset});

  @override
  Widget build(BuildContext context) {
    final p = row.payment;
    final paid = p.status == PaymentStatus.paid;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.apartment.label,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 2),
              Text('${row.resident.fullName}  -  due day ${row.resident.billingDay}',
                  style: const TextStyle(color: AppColors.muted)),
            ]),
          ),
          StatusChip(p.status),
          PopupMenuButton<String>(
            onSelected: (v) => onReset(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'reset', child: Text('Clear payments for this month')),
            ],
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _kv('Due', money(p.amountDue))),
          Expanded(child: _kv('Paid', money(p.amountPaid))),
          Expanded(child: _kv('Remaining', money(p.getRemainingBalance()))),
        ]),
        if (p.paymentDate != null) ...[
          const SizedBox(height: 8),
          Text('Last payment ${fmtDate(p.paymentDate!)} via ${p.paymentMethod ?? '-'}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: paid ? null : onPay,
              icon: const Icon(Icons.add_card, size: 20),
              label: Text(paid ? 'Settled' : 'Record payment'),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: paid ? null : onWhatsApp,
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.whatsapp,
                  padding: const EdgeInsets.symmetric(horizontal: 16)),
              child: const Row(children: [
                Icon(Icons.chat, size: 20),
                SizedBox(width: 6),
                Text('WhatsApp bill'),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _kv(String k, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(v, style: const TextStyle(fontWeight: FontWeight.w700))),
      ]);
}

class _PaymentInput {
  final double amount;
  final DateTime date;
  final String method;
  _PaymentInput(this.amount, this.date, this.method);
}

class _PaymentSheet extends StatefulWidget {
  final BillRow row;
  const _PaymentSheet({required this.row});

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _amount;
  DateTime _date = DateTime.now();
  String _method = paymentMethods.first;

  @override
  void initState() {
    super.initState();
    final rem = widget.row.payment.getRemainingBalance();
    _amount = TextEditingController(text: '$rem'.replaceAll(RegExp(r'\.0$'), ''));
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Record payment',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('${r.apartment.label}  -  ${r.resident.fullName}',
              style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount received', prefixText: 'EGP '),
            validator: (v) {
              final n = double.tryParse((v ?? '').trim());
              return (n == null || n <= 0) ? 'Enter an amount' : null;
            },
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final d = await pickDate(context, _date);
                  if (d != null) setState(() => _date = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Payment date'),
                  child: Text(fmtDate(_date)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _method,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Method'),
                items: [for (final m in paymentMethods) DropdownMenuItem(value: m, child: Text(m, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => _method = v ?? _method),
              ),
            ),
          ]),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                if (!_form.currentState!.validate()) return;
                Navigator.pop(context, _PaymentInput(double.parse(_amount.text.trim()), _date, _method));
              },
              child: const Text('Save payment'),
            ),
          ),
        ]),
      ),
    );
  }
}
