import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

class UnitFormScreen extends StatefulWidget {
  final Apartment? apartment;
  final Resident? resident;
  const UnitFormScreen({super.key, this.apartment, this.resident});

  @override
  State<UnitFormScreen> createState() => _UnitFormScreenState();
}

class _UnitFormScreenState extends State<UnitFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _unit;
  late final TextEditingController _building;
  late final TextEditingController _rent;
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late int _billingDay;
  late DateTime _leaseStart;
  late bool _vacant;

  bool get _editing => widget.apartment != null;

  @override
  void initState() {
    super.initState();
    final a = widget.apartment;
    final r = widget.resident;
    _unit = TextEditingController(text: a?.unitNumber ?? '');
    _building = TextEditingController(text: a?.buildingName ?? '');
    _rent = TextEditingController(text: a == null ? '' : '${a.baseRent}'.replaceAll(RegExp(r'\.0$'), ''));
    _name = TextEditingController(text: r?.fullName ?? '');
    _phone = TextEditingController(text: r?.whatsappPhone ?? '');
    _billingDay = r?.billingDay ?? 1;
    _leaseStart = r?.moveInDate ?? DateTime.now();
    _vacant = _editing && r == null;
  }

  @override
  void dispose() {
    for (final c in [_unit, _building, _rent, _name, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final apt = Apartment(
      id: widget.apartment?.id,
      unitNumber: _unit.text.trim(),
      buildingName: _building.text.trim().isEmpty ? null : _building.text.trim(),
      baseRent: double.parse(_rent.text.trim()),
    );
    final res = _vacant
        ? null
        : Resident(
            id: widget.resident?.id,
            apartmentId: apt.id ?? 0,
            fullName: _name.text.trim(),
            whatsappPhone: _phone.text.trim(),
            billingDay: _billingDay,
            moveInDate: _leaseStart,
          );
    await DatabaseHelper.instance.saveUnit(apartment: apt, resident: res, vacant: _vacant);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _archive() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Archive this unit?'),
        content: const Text(
            'It disappears from your lists and stops generating bills. Past payments stay in reports.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Archive')),
        ],
      ),
    );
    if (ok == true) {
      await DatabaseHelper.instance.archiveApartment(widget.apartment!.id!);
      if (mounted) Navigator.of(context).pop();
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit unit' : 'Add unit'),
        actions: [
          if (_editing)
            IconButton(
                tooltip: 'Archive unit',
                onPressed: _archive,
                icon: const Icon(Icons.archive_outlined)),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            const Text('Unit', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextFormField(
                  controller: _unit,
                  decoration: const InputDecoration(labelText: 'Unit number'),
                  validator: _required,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _building,
                  decoration: const InputDecoration(labelText: 'Building (optional)'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _rent,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Monthly rent', prefixText: 'EGP '),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                return (n == null || n <= 0) ? 'Enter a rent amount' : null;
              },
            ),
            const SizedBox(height: 22),
            Row(children: [
              const Expanded(
                child: Text('Resident',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              const Text('Vacant', style: TextStyle(color: AppColors.muted)),
              Switch(value: _vacant, onChanged: (v) => setState(() => _vacant = v)),
            ]),
            if (!_vacant) ...[
              const SizedBox(height: 6),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'WhatsApp number',
                  helperText: 'Local (01012345678) or with country code (+20...)',
                ),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                  return digits.length < 8 ? 'Enter a valid phone number' : null;
                },
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _billingDay,
                    decoration: const InputDecoration(labelText: 'Billing day'),
                    items: [
                      for (var i = 1; i <= 31; i++)
                        DropdownMenuItem(value: i, child: Text('Day $i')),
                    ],
                    onChanged: (v) => setState(() => _billingDay = v ?? 1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      final d = await pickDate(context, _leaseStart);
                      if (d != null) setState(() => _leaseStart = d);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Lease start'),
                      child: Text(fmtDate(_leaseStart)),
                    ),
                  ),
                ),
              ]),
            ],
            const SizedBox(height: 26),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Save unit'),
            ),
          ],
        ),
      ),
    );
  }
}
