import 'dart:math';

enum PaymentStatus { paid, partial, unpaid }

PaymentStatus statusFromDb(String s) => PaymentStatus.values.firstWhere(
    (e) => e.name.toUpperCase() == s,
    orElse: () => PaymentStatus.unpaid);

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const paymentMethods = ['Cash', 'Bank Transfer', 'InstaPay / Wallet'];

const expenseCategories = [
  'Maintenance',
  'Repair',
  'Plumbing',
  'Electricity',
  'Water',
  'Gas',
  'Cleaning',
  'Tax',
  'Other',
];

class Apartment {
  final int? id;
  final String unitNumber;
  final String? buildingName;
  final double baseRent;
  final bool isOccupied;
  final bool isArchived;

  const Apartment({
    this.id,
    required this.unitNumber,
    this.buildingName,
    required this.baseRent,
    this.isOccupied = true,
    this.isArchived = false,
  });

  String get label => (buildingName == null || buildingName!.trim().isEmpty)
      ? 'Unit $unitNumber'
      : 'Unit $unitNumber, ${buildingName!.trim()}';

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'unit_number': unitNumber,
        'building_name': buildingName,
        'base_rent': baseRent,
        'is_occupied': isOccupied ? 1 : 0,
        'is_archived': isArchived ? 1 : 0,
      };

  factory Apartment.fromMap(Map<String, Object?> m) => Apartment(
        id: m['id'] as int?,
        unitNumber: m['unit_number'] as String,
        buildingName: m['building_name'] as String?,
        baseRent: (m['base_rent'] as num).toDouble(),
        isOccupied: (m['is_occupied'] as int? ?? 1) == 1,
        isArchived: (m['is_archived'] as int? ?? 0) == 1,
      );
}

class Resident {
  final int? id;
  final int apartmentId;
  final String fullName;
  final String whatsappPhone;
  final int billingDay;
  final DateTime moveInDate;
  final bool isActive;

  const Resident({
    this.id,
    required this.apartmentId,
    required this.fullName,
    required this.whatsappPhone,
    required this.billingDay,
    required this.moveInDate,
    this.isActive = true,
  });

  /// Digits only, with country code. A leading 0 is treated as an Egyptian
  /// local number (01012345678 -> 201012345678).
  String formatPhoneForUrl({String defaultCountryCode = '20'}) {
    var d = whatsappPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('00')) {
      d = d.substring(2);
    } else if (d.startsWith('0')) {
      d = defaultCountryCode + d.substring(1);
    }
    return d;
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'apartment_id': apartmentId,
        'full_name': fullName,
        'whatsapp_phone': whatsappPhone,
        'billing_day': billingDay,
        'move_in_date': isoDate(moveInDate),
        'is_active': isActive ? 1 : 0,
      };

  factory Resident.fromMap(Map<String, Object?> m) => Resident(
        id: m['id'] as int?,
        apartmentId: m['apartment_id'] as int,
        fullName: m['full_name'] as String,
        whatsappPhone: m['whatsapp_phone'] as String,
        billingDay: m['billing_day'] as int,
        moveInDate: DateTime.parse(m['move_in_date'] as String),
        isActive: (m['is_active'] as int? ?? 1) == 1,
      );
}

class RentPayment {
  final int? id;
  final int residentId;
  final int apartmentId;
  final double amountDue;
  final double amountPaid;
  final int billingMonth;
  final int billingYear;
  final DateTime? paymentDate;
  final PaymentStatus status;
  final String? paymentMethod;

  const RentPayment({
    this.id,
    required this.residentId,
    required this.apartmentId,
    required this.amountDue,
    this.amountPaid = 0,
    required this.billingMonth,
    required this.billingYear,
    this.paymentDate,
    this.status = PaymentStatus.unpaid,
    this.paymentMethod,
  });

  double getRemainingBalance() => max(0, amountDue - amountPaid);

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'resident_id': residentId,
        'apartment_id': apartmentId,
        'amount_due': amountDue,
        'amount_paid': amountPaid,
        'billing_month': billingMonth,
        'billing_year': billingYear,
        'payment_date': paymentDate == null ? null : isoDate(paymentDate!),
        'status': status.name.toUpperCase(),
        'payment_method': paymentMethod,
      };

  factory RentPayment.fromMap(Map<String, Object?> m) => RentPayment(
        id: m['id'] as int?,
        residentId: m['resident_id'] as int,
        apartmentId: m['apartment_id'] as int,
        amountDue: (m['amount_due'] as num).toDouble(),
        amountPaid: (m['amount_paid'] as num).toDouble(),
        billingMonth: m['billing_month'] as int,
        billingYear: m['billing_year'] as int,
        paymentDate: m['payment_date'] == null
            ? null
            : DateTime.parse(m['payment_date'] as String),
        status: statusFromDb(m['status'] as String),
        paymentMethod: m['payment_method'] as String?,
      );
}

class Expense {
  final int? id;
  final int? apartmentId; // null = whole building
  final String category;
  final String? description;
  final double amount;
  final DateTime expenseDate;
  final String? receiptNote;

  const Expense({
    this.id,
    this.apartmentId,
    required this.category,
    this.description,
    required this.amount,
    required this.expenseDate,
    this.receiptNote,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'apartment_id': apartmentId,
        'category': category,
        'description': description,
        'amount': amount,
        'expense_date': isoDate(expenseDate),
        'receipt_note': receiptNote,
      };

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int?,
        apartmentId: m['apartment_id'] as int?,
        category: m['category'] as String,
        description: m['description'] as String?,
        amount: (m['amount'] as num).toDouble(),
        expenseDate: DateTime.parse(m['expense_date'] as String),
        receiptNote: m['receipt_note'] as String?,
      );
}

/// A payment joined with its resident and apartment for display.
class BillRow {
  final RentPayment payment;
  final Resident resident;
  final Apartment apartment;
  const BillRow(this.payment, this.resident, this.apartment);
}
