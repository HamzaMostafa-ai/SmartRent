import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../db.dart';
import '../models.dart';
import '../services/financial_calculator.dart';
import '../services/transcript_generator.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _db = DatabaseHelper.instance;
  final _calc = FinancialCalculator();
  final _gen = TranscriptGenerator();

  late DateTimeRange _range;
  int? _aptId;
  List<Apartment> _apartments = [];
  bool _busy = false;
  File? _lastFile;
  late Future<(List<RentPayment>, List<Expense>)> _preview;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _range = DateTimeRange(start: DateTime(now.year, now.month, 1), end: DateTime(now.year, now.month + 1, 0));
    _preview = _loadData();
    _db.changes.addListener(_refresh);
    _loadApartments();
  }

  @override
  void dispose() {
    _db.changes.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _loadApartments() async {
    final a = await _db.getApartments(includeArchived: true);
    if (mounted) setState(() => _apartments = a);
  }

  void _refresh() {
    if (!mounted) return;
    _loadApartments();
    setState(() => _preview = _loadData());
  }

  Future<(List<RentPayment>, List<Expense>)> _loadData() async {
    final p = await _db.getPaymentsInRange(_range.start, _range.end, apartmentId: _aptId);
    final e = await _db.getExpensesInRange(_range.start, _range.end, apartmentId: _aptId);
    return (p, e);
  }

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _range,
    );
    if (r != null) {
      setState(() {
        _range = r;
        _preview = _loadData();
      });
    }
  }

  Future<void> _export(bool pdf) async {
    setState(() => _busy = true);
    try {
      final (payments, expenses) = await _loadData();
      final apts = {for (final a in await _db.getApartments(includeArchived: true)) a.id!: a};
      final res = {for (final r in await _db.getAllResidents()) r.id!: r};
      final scope = _aptId == null ? 'All units' : (apts[_aptId]?.label ?? 'Unit');
      final file = pdf
          ? await _gen.generatePdfTranscript(
              start: _range.start, end: _range.end, payments: payments, expenses: expenses,
              apartments: apts, residents: res, scope: scope)
          : await _gen.generateCsvTranscript(
              start: _range.start, end: _range.end, payments: payments, expenses: expenses,
              apartments: apts, residents: res, scope: scope);
      if (!mounted) return;
      setState(() => _lastFile = file);
      snack(context, 'Saved ${file.path.split('/').last}');
    } catch (e) {
      if (mounted) snack(context, 'Export failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _pickRange,
            child: InputDecorator(
              decoration: const InputDecoration(
                  labelText: 'Date range', suffixIcon: Icon(Icons.date_range)),
              child: Text('${fmtDate(_range.start)}  to  ${fmtDate(_range.end)}'),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            value: _apartments.any((a) => a.id == _aptId) ? _aptId : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Unit'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('All units')),
              for (final a in _apartments)
                DropdownMenuItem<int?>(value: a.id, child: Text(a.label, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() {
              _aptId = v;
              _preview = _loadData();
            }),
          ),
          const SizedBox(height: 16),
          FutureBuilder<(List<RentPayment>, List<Expense>)>(
            future: _preview,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Padding(
                    padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
              }
              final (p, e) = snap.data!;
              final income = _calc.calculateTotalIncome(p);
              final spent = _calc.calculateTotalExpenses(e);
              final net = income - spent;
              return AppCard(
                child: Column(children: [
                  _line('Rent collected', money(income), AppColors.good),
                  _line('Expenses', money(spent), AppColors.bad),
                  const Divider(height: 22),
                  _line('Net gain', '${net < 0 ? '-' : ''}${money(net.abs())}', AppColors.blue, big: true),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('${p.length} rent records, ${e.length} expenses',
                        style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ),
                ]),
              );
            },
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _export(true),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Export PDF'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _busy ? null : () => _export(false),
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text('Export CSV'),
              ),
            ),
          ]),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator()),
          if (_lastFile != null) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Last export', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(_lastFile!.path,
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => Share.shareXFiles([XFile(_lastFile!.path)]),
                  icon: const Icon(Icons.ios_share),
                  label: const Text('Share or open'),
                ),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(String k, String v, Color c, {bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k, style: TextStyle(fontSize: big ? 16 : 14, fontWeight: big ? FontWeight.w800 : FontWeight.w500))),
          Text(v, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: big ? 20 : 15)),
        ]),
      );
}
