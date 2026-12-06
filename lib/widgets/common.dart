import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../theme.dart';

final _numFmt = NumberFormat('#,##0.##');
String money(double v) => 'EGP ${_numFmt.format(v)}';
String fmtDate(DateTime d) => DateFormat('d MMM yyyy').format(d);
String monthLabel(int month, int year) =>
    DateFormat('MMMM yyyy').format(DateTime(year, month));

void snack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? AppColors.bad : AppColors.navy,
      behavior: SnackBarBehavior.floating,
    ));
}

class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/logo/logo.png', width: size, height: size, fit: BoxFit.contain);
}

class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class StatusChip extends StatelessWidget {
  final PaymentStatus status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      PaymentStatus.paid => ('Paid', AppColors.good),
      PaymentStatus.partial => ('Partial', AppColors.warn),
      PaymentStatus.unpaid => ('Unpaid', AppColors.bad),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const EmptyState({super.key, required this.icon, required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: AppColors.sky),
          const SizedBox(height: 14),
          Text(title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted)),
        ]),
      ),
    );
  }
}

class PeriodSwitcher extends StatelessWidget {
  final String label;
  final VoidCallback onPrev;
  final VoidCallback? onNext;
  final Color? color;
  const PeriodSwitcher({super.key, required this.label, required this.onPrev, this.onNext, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.ink;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(onPressed: onPrev, icon: Icon(Icons.chevron_left, color: c)),
        Text(label,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c)),
        IconButton(
            onPressed: onNext,
            icon: Icon(Icons.chevron_right,
                color: onNext == null ? c.withOpacity(0.3) : c)),
      ],
    );
  }
}

Future<DateTime?> pickDate(BuildContext context, DateTime initial) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
}
