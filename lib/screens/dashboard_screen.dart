import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../services/financial_calculator.dart';
import '../theme.dart';
import '../widgets/common.dart';

class _DashData {
  final List<RentPayment> payments;
  final List<Expense> expenses;
  final List<Apartment> apartments;
  _DashData(this.payments, this.expenses, this.apartments);
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _db = DatabaseHelper.instance;
  final _calc = FinancialCalculator();
  bool _yearly = false;
  DateTime _anchor = DateTime(DateTime.now().year, DateTime.now().month);
  int? _aptId;
  late Future<_DashData> _future;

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

  void _reload() {
    if (mounted) setState(() => _future = _load());
  }

  DateTimeRange get _range => _yearly
      ? DateTimeRange(start: DateTime(_anchor.year, 1, 1), end: DateTime(_anchor.year, 12, 31))
      : DateTimeRange(
          start: DateTime(_anchor.year, _anchor.month, 1),
          end: DateTime(_anchor.year, _anchor.month + 1, 0));

  Future<_DashData> _load() async {
    final apts = await _db.getApartments();
    if (_aptId != null && !apts.any((a) => a.id == _aptId)) _aptId = null;
    final r = _range;
    final payments = await _db.getPaymentsInRange(r.start, r.end, apartmentId: _aptId);
    final expenses = await _db.getExpensesInRange(r.start, r.end, apartmentId: _aptId);
    return _DashData(payments, expenses, apts);
  }

  void _shift(int delta) {
    setState(() {
      _anchor = _yearly
          ? DateTime(_anchor.year + delta, _anchor.month)
          : DateTime(_anchor.year, _anchor.month + delta);
      _future = _load();
    });
  }

  bool get _canForward {
    final now = DateTime.now();
    return _yearly ? _anchor.year < now.year : DateTime(_anchor.year, _anchor.month).isBefore(DateTime(now.year, now.month));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<_DashData>(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final d = snap.data!;
            final income = _calc.calculateTotalIncome(d.payments);
            final spent = _calc.calculateTotalExpenses(d.expenses);
            final net = _calc.calculateNetGain(d.payments, d.expenses);
            final out = _calc.calculateOutstanding(d.payments);
            final cats = _calc.expensesByCategory(d.expenses);
            final label = _yearly ? '${_anchor.year}' : monthLabel(_anchor.month, _anchor.year);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  decoration: BoxDecoration(
                    gradient: brandGradient,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const AppLogo(size: 34),
                        const SizedBox(width: 10),
                        const Text('Apartment Management',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                      ]),
                      const SizedBox(height: 22),
                      const Text('Net gain',
                          style: TextStyle(color: Colors.white70, fontSize: 14)),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${net < 0 ? '-' : ''}${money(net.abs())}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(height: 6),
                      PeriodSwitcher(
                        label: label,
                        color: Colors.white,
                        onPrev: () => _shift(-1),
                        onNext: _canForward ? () => _shift(1) : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Month')),
                        ButtonSegment(value: true, label: Text('Year')),
                      ],
                      selected: {_yearly},
                      onSelectionChanged: (s) => setState(() {
                        _yearly = s.first;
                        _future = _load();
                      }),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  value: _aptId,
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('All units')),
                    for (final a in d.apartments)
                      DropdownMenuItem<int?>(value: a.id, child: Text(a.label)),
                  ],
                  onChanged: (v) => setState(() {
                    _aptId = v;
                    _future = _load();
                  }),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  _Tile('Collected', income, AppColors.good, Icons.south_west),
                  const SizedBox(width: 10),
                  _Tile('Expenses', spent, AppColors.bad, Icons.north_east),
                  const SizedBox(width: 10),
                  _Tile('Outstanding', out, AppColors.warn, Icons.hourglass_bottom),
                ]),
                const SizedBox(height: 18),
                const Text('Expenses by category',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (cats.isEmpty)
                  const AppCard(
                      child: Text('No expenses logged for this period.',
                          style: TextStyle(color: AppColors.muted)))
                else
                  AppCard(
                    child: Column(children: [
                      for (final e in cats.entries)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(children: [
                            Row(children: [
                              Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
                              Text(money(e.value)),
                            ]),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: spent == 0 ? 0 : e.value / spent,
                                minHeight: 7,
                                backgroundColor: AppColors.paper,
                                color: AppColors.sky,
                              ),
                            ),
                          ]),
                        ),
                    ]),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final IconData icon;
  const _Tile(this.label, this.value, this.color, this.icon);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(money(value),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      ),
    );
  }
}
