import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../services/financial_calculator.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'expense_form_screen.dart';

class _ExpData {
  final List<Expense> expenses;
  final Map<int, Apartment> apartments;
  _ExpData(this.expenses, this.apartments);
}

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final _db = DatabaseHelper.instance;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<_ExpData> _future;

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

  Future<_ExpData> _load() async {
    final e = await _db.getExpensesByPeriod(_month.month, _month.year);
    final a = await _db.getApartments(includeArchived: true);
    return _ExpData(e, {for (final x in a) x.id!: x});
  }

  void _reload() {
    if (mounted) setState(() => _future = _load());
  }

  void _shift(int d) => setState(() {
        _month = DateTime(_month.year, _month.month + d);
        _future = _load();
      });

  bool get _canForward {
    final now = DateTime.now();
    return _month.isBefore(DateTime(now.year, now.month));
  }

  void _open([Expense? e]) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => ExpenseFormScreen(expense: e)));

  IconData _icon(String c) => switch (c) {
        'Plumbing' => Icons.plumbing,
        'Electricity' => Icons.bolt,
        'Water' => Icons.water_drop_outlined,
        'Gas' => Icons.local_fire_department_outlined,
        'Cleaning' => Icons.cleaning_services_outlined,
        'Tax' => Icons.account_balance_outlined,
        'Repair' => Icons.build_outlined,
        'Maintenance' => Icons.handyman_outlined,
        _ => Icons.receipt_long_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: const Text('Log expense'),
      ),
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
          child: FutureBuilder<_ExpData>(
            future: _future,
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final d = snap.data!;
              if (d.expenses.isEmpty) {
                return const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No expenses this month',
                  message: 'Log repairs, utilities and taxes so your net gain stays accurate.',
                );
              }
              final total = FinancialCalculator().calculateTotalExpenses(d.expenses);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                children: [
                  AppCard(
                    child: Row(children: [
                      const Expanded(
                          child: Text('Total this month',
                              style: TextStyle(color: AppColors.muted))),
                      Text(money(total),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.bad)),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  for (final e in d.expenses) ...[
                    AppCard(
                      onTap: () => _open(e),
                      child: Row(children: [
                        CircleAvatar(
                          backgroundColor: AppColors.sky.withOpacity(0.14),
                          child: Icon(_icon(e.category), color: AppColors.sky),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(e.category, style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text(
                              '${e.apartmentId == null ? 'Whole building' : (d.apartments[e.apartmentId]?.label ?? 'Unit')}  -  ${fmtDate(e.expenseDate)}',
                              style: const TextStyle(color: AppColors.muted, fontSize: 12),
                            ),
                            if ((e.description ?? '').isNotEmpty)
                              Text(e.description!, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                        Text(money(e.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ]),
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
