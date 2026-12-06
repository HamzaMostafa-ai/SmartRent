import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'unit_form_screen.dart';

class _UnitsData {
  final List<Apartment> apartments;
  final Map<int, Resident> residents; // active resident by apartment id
  _UnitsData(this.apartments, this.residents);
}

class UnitsScreen extends StatefulWidget {
  const UnitsScreen({super.key});

  @override
  State<UnitsScreen> createState() => _UnitsScreenState();
}

class _UnitsScreenState extends State<UnitsScreen> {
  final _db = DatabaseHelper.instance;
  late Future<_UnitsData> _future;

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

  Future<_UnitsData> _load() async {
    final apts = await _db.getApartments();
    final res = (await _db.getAllResidents()).where((r) => r.isActive);
    return _UnitsData(apts, {for (final r in res) r.apartmentId: r});
  }

  void _open([Apartment? apt, Resident? res]) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => UnitFormScreen(apartment: apt, resident: res)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Units & residents')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: const Text('Add unit'),
      ),
      body: FutureBuilder<_UnitsData>(
        future: _future,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final d = snap.data!;
          if (d.apartments.isEmpty) {
            return const EmptyState(
              icon: Icons.apartment,
              title: 'No units yet',
              message: 'Add your first apartment and its resident to start tracking rent.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            itemCount: d.apartments.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final a = d.apartments[i];
              final r = d.residents[a.id];
              return AppCard(
                onTap: () => _open(a, r),
                child: Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: brandGradient,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(a.unitNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(
                        r == null
                            ? 'Vacant'
                            : '${r.fullName}  -  bills on day ${r.billingDay}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(money(a.baseRent), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const Text('per month', style: TextStyle(color: AppColors.muted, fontSize: 11)),
                  ]),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}
