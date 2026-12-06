import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';

class WhatsAppService {
  String buildBillMessage({
    required Resident resident,
    required Apartment apartment,
    required RentPayment payment,
    double previousBalance = 0,
  }) {
    final money = NumberFormat('#,##0.##');
    final daysInMonth =
        DateTime(payment.billingYear, payment.billingMonth + 1, 0).day;
    final dueDay =
        resident.billingDay > daysInMonth ? daysInMonth : resident.billingDay;
    final dueDate = DateTime(payment.billingYear, payment.billingMonth, dueDay);
    final period =
        DateFormat('MMMM yyyy').format(DateTime(payment.billingYear, payment.billingMonth));

    final remaining = payment.getRemainingBalance();
    final total = remaining + previousBalance;

    final b = StringBuffer()
      ..writeln('Hello ${resident.fullName},')
      ..writeln()
      ..writeln('Rent reminder for ${apartment.label} - $period.')
      ..writeln('Due date: ${DateFormat('d MMMM yyyy').format(dueDate)} '
          '(billing day $dueDay)')
      ..writeln()
      ..writeln('Base rent: EGP ${money.format(payment.amountDue)}');
    if (payment.amountPaid > 0) {
      b.writeln('Paid so far: EGP ${money.format(payment.amountPaid)}');
    }
    if (previousBalance > 0) {
      b.writeln('Previous balance: EGP ${money.format(previousBalance)}');
    }
    b
      ..writeln('*Total due: EGP ${money.format(total)}*')
      ..writeln()
      ..write('Please send your payment by the due date. Thank you!');
    return b.toString();
  }

  /// Opens WhatsApp on the resident's chat with the bill pre-filled.
  Future<bool> sendBillReminder({
    required Resident resident,
    required Apartment apartment,
    required RentPayment payment,
    double previousBalance = 0,
  }) async {
    final msg = buildBillMessage(
      resident: resident,
      apartment: apartment,
      payment: payment,
      previousBalance: previousBalance,
    );
    final uri = Uri.parse(
        'https://wa.me/${resident.formatPhoneForUrl()}?text=${Uri.encodeComponent(msg)}');
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
