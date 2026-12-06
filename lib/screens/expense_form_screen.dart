import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../widgets/common.dart';

class ExpenseFormScreen extends StatefulWidget {
  final Expense? expense;
  const ExpenseFormScreen({super.key, this.expense});

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _db = DatabaseHelper.instance;
  final _form = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _desc;
  late final TextEditingController _receipt;
  late String _category;
  late DateTime _date;
  int? _aptId;
  List<Apartment> _apartments = [];

  bool get _editing => widget.expense != null;

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    _amount = TextEditingController(text: e == null ? '' : '${e.amount}'.replaceAll(RegExp(r'\.0$'), ''));
    _desc = TextEditingController(text: e?.description ?? '');
    _receipt = TextEditingController(text: e?.receiptNote ?? '');
    _category = e?.category ?? expenseCategories.first;
    if (!expenseCategories.contains(_category)) _category = 'Other';
    _date = e?.expenseDate ?? DateTime.now();
    _aptId = e?.apartmentId;
    _db.getApartments().then((a) {
      if (!mounted) return;
      setState(() {
        _apartments = a;
        if (_aptId != null && !a.any((x) => x.id == _aptId)) _aptId = null;
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _desc.dispose();
    _receipt.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final e = Expense(
      id: widget.expense?.id,
      apartmentId: _aptId,
      category: _category,
      description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      amount: double.parse(_amount.text.trim()),
      expenseDate: _date,
      receiptNote: _receipt.text.trim().isEmpty ? null : _receipt.text.trim(),
    );
    if (_editing) {
      await _db.updateExpense(e);
    } else {
      await _db.insertExpense(e);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this expense?'),
        content: const Text('This changes your net gain and cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await _db.deleteExpense(widget.expense!.id!);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit expense' : 'Log expense'),
        actions: [
          if (_editing)
            IconButton(tooltip: 'Delete', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount', prefixText: 'EGP '),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                return (n == null || n <= 0) ? 'Enter an amount' : null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [for (final c in expenseCategories) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              value: _aptId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Applies to'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Whole building')),
                for (final a in _apartments)
                  DropdownMenuItem<int?>(value: a.id, child: Text(a.label, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _aptId = v),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final d = await pickDate(context, _date);
                if (d != null) setState(() => _date = d);
              },
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Date'),
                child: Text(fmtDate(_date)),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _receipt,
              decoration: const InputDecoration(
                  labelText: 'Receipt note (optional)', helperText: 'Invoice number, shop name, etc.'),
            ),
            const SizedBox(height: 26),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: Text(_editing ? 'Save changes' : 'Save expense'),
            ),
          ],
        ),
      ),
    );
  }
}
