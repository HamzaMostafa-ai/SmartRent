import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Local-first SQLite persistence. Every write bumps [changes] so screens refresh.
class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _database;
  final ValueNotifier<int> changes = ValueNotifier<int>(0);
  void _notify() => changes.value++;

  Future<Database> get db async => _database ??= await initDB();

  Future<Database> initDB() async {
    final path = p.join(await getDatabasesPath(), 'rent_manager.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, v) async {
        await d.execute('''
CREATE TABLE apartments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  unit_number TEXT NOT NULL,
  building_name TEXT,
  base_rent REAL NOT NULL,
  is_occupied INTEGER DEFAULT 1,
  is_archived INTEGER DEFAULT 0
)''');
        await d.execute('''
CREATE TABLE residents (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  apartment_id INTEGER NOT NULL,
  full_name TEXT NOT NULL,
  whatsapp_phone TEXT NOT NULL,
  billing_day INTEGER NOT NULL,
  move_in_date TEXT NOT NULL,
  is_active INTEGER DEFAULT 1,
  FOREIGN KEY (apartment_id) REFERENCES apartments(id) ON DELETE CASCADE
)''');
        await d.execute('''
CREATE TABLE rent_payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  resident_id INTEGER NOT NULL,
  apartment_id INTEGER NOT NULL,
  amount_due REAL NOT NULL,
  amount_paid REAL NOT NULL DEFAULT 0.0,
  billing_month INTEGER NOT NULL,
  billing_year INTEGER NOT NULL,
  payment_date TEXT,
  status TEXT CHECK(status IN ('PAID', 'PARTIAL', 'UNPAID')) NOT NULL,
  payment_method TEXT,
  FOREIGN KEY (resident_id) REFERENCES residents(id),
  FOREIGN KEY (apartment_id) REFERENCES apartments(id)
)''');
        await d.execute('''
CREATE TABLE expenses (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  apartment_id INTEGER,
  category TEXT NOT NULL,
  description TEXT,
  amount REAL NOT NULL,
  expense_date TEXT NOT NULL,
  receipt_note TEXT,
  FOREIGN KEY (apartment_id) REFERENCES apartments(id) ON DELETE SET NULL
)''');
        await d.execute(
            'CREATE UNIQUE INDEX idx_payment_period ON rent_payments(resident_id, billing_month, billing_year)');
      },
    );
  }

  // ---------------------------------------------------------------- units

  Future<List<Apartment>> getApartments({bool includeArchived = false}) async {
    final d = await db;
    final rows = await d.query('apartments',
        where: includeArchived ? null : 'is_archived = 0',
        orderBy: 'building_name COLLATE NOCASE, unit_number COLLATE NOCASE');
    return rows.map(Apartment.fromMap).toList();
  }

  Future<List<Resident>> getAllResidents() async {
    final d = await db;
    return (await d.query('residents')).map(Resident.fromMap).toList();
  }

  Future<Resident?> getResidentById(int id) async {
    final d = await db;
    final rows = await d.query('residents', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Resident.fromMap(rows.first);
  }

  Future<Resident?> getActiveResident(int apartmentId) async {
    final d = await db;
    final rows = await d.query('residents',
        where: 'apartment_id = ? AND is_active = 1',
        whereArgs: [apartmentId],
        limit: 1);
    return rows.isEmpty ? null : Resident.fromMap(rows.first);
  }

  /// Saves a unit and (unless [vacant]) its active resident in one transaction.
  Future<void> saveUnit({
    required Apartment apartment,
    Resident? resident,
    required bool vacant,
  }) async {
    final d = await db;
    await d.transaction((txn) async {
      final data = Apartment(
        id: apartment.id,
        unitNumber: apartment.unitNumber,
        buildingName: apartment.buildingName,
        baseRent: apartment.baseRent,
        isOccupied: !vacant,
      ).toMap();
      int aptId;
      if (apartment.id == null) {
        aptId = await txn.insert('apartments', data);
      } else {
        aptId = apartment.id!;
        await txn.update('apartments', data,
            where: 'id = ?', whereArgs: [aptId]);
      }
      if (vacant || resident == null) {
        await txn.update('residents', {'is_active': 0},
            where: 'apartment_id = ?', whereArgs: [aptId]);
        return;
      }
      final map = Resident(
        id: resident.id,
        apartmentId: aptId,
        fullName: resident.fullName,
        whatsappPhone: resident.whatsappPhone,
        billingDay: resident.billingDay,
        moveInDate: resident.moveInDate,
      ).toMap();
      if (resident.id == null) {
        await txn.update('residents', {'is_active': 0},
            where: 'apartment_id = ?', whereArgs: [aptId]);
        await txn.insert('residents', map);
      } else {
        await txn.update('residents', map,
            where: 'id = ?', whereArgs: [resident.id]);
      }
    });
    _notify();
  }

  Future<void> archiveApartment(int id) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.update('apartments', {'is_archived': 1, 'is_occupied': 0},
          where: 'id = ?', whereArgs: [id]);
      await txn.update('residents', {'is_active': 0},
          where: 'apartment_id = ?', whereArgs: [id]);
    });
    _notify();
  }

  // ------------------------------------------------------------- payments

  /// Creates an UNPAID bill for every active resident that has none for the
  /// given month (never before move-in, never for future months).
  Future<void> ensureMonthlyBills(int month, int year) async {
    final now = DateTime.now();
    if (DateTime(year, month).isAfter(DateTime(now.year, now.month))) return;
    final d = await db;
    final apts = {
      for (final a in await getApartments()) a.id!: a,
    };
    final residents = (await d.query('residents', where: 'is_active = 1'))
        .map(Resident.fromMap);
    final nextMonth = DateTime(year, month + 1, 1);
    await d.transaction((txn) async {
      for (final r in residents) {
        final apt = apts[r.apartmentId];
        if (apt == null || !apt.isOccupied) continue;
        if (!r.moveInDate.isBefore(nextMonth)) continue;
        await txn.insert(
          'rent_payments',
          RentPayment(
            residentId: r.id!,
            apartmentId: apt.id!,
            amountDue: apt.baseRent,
            billingMonth: month,
            billingYear: year,
          ).toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  Future<List<RentPayment>> getPaymentsByPeriod(int month, int year,
      {int? apartmentId}) async {
    final d = await db;
    final rows = await d.query('rent_payments',
        where: 'billing_month = ? AND billing_year = ?'
            '${apartmentId != null ? ' AND apartment_id = ?' : ''}',
        whereArgs: [month, year, if (apartmentId != null) apartmentId]);
    return rows.map(RentPayment.fromMap).toList();
  }

  /// Payments whose billing month falls between [start] and [end] (inclusive).
  Future<List<RentPayment>> getPaymentsInRange(DateTime start, DateTime end,
      {int? apartmentId}) async {
    final d = await db;
    final rows = await d.query('rent_payments',
        where: '(billing_year * 12 + billing_month) BETWEEN ? AND ?'
            '${apartmentId != null ? ' AND apartment_id = ?' : ''}',
        whereArgs: [
          start.year * 12 + start.month,
          end.year * 12 + end.month,
          if (apartmentId != null) apartmentId,
        ],
        orderBy: 'billing_year, billing_month');
    return rows.map(RentPayment.fromMap).toList();
  }

  Future<List<BillRow>> getBillRows(int month, int year) async {
    await ensureMonthlyBills(month, year);
    final payments = await getPaymentsByPeriod(month, year);
    final apts = {for (final a in await getApartments(includeArchived: true)) a.id!: a};
    final res = {for (final r in await getAllResidents()) r.id!: r};
    final rows = <BillRow>[];
    for (final pay in payments) {
      final a = apts[pay.apartmentId];
      final r = res[pay.residentId];
      if (a == null || r == null || a.isArchived) continue;
      rows.add(BillRow(pay, r, a));
    }
    rows.sort((x, y) => x.apartment.unitNumber
        .toLowerCase()
        .compareTo(y.apartment.unitNumber.toLowerCase()));
    return rows;
  }

  Future<double> getPreviousBalance(int residentId, int month, int year) async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT COALESCE(SUM(MAX(amount_due - amount_paid, 0)), 0) AS bal '
        'FROM rent_payments WHERE resident_id = ? '
        'AND (billing_year * 12 + billing_month) < ?',
        [residentId, year * 12 + month]);
    return (rows.first['bal'] as num).toDouble();
  }

  Future<void> recordPayment({
    required int paymentId,
    required double amount,
    required DateTime date,
    required String method,
  }) async {
    final d = await db;
    await d.transaction((txn) async {
      final rows = await txn
          .query('rent_payments', where: 'id = ?', whereArgs: [paymentId]);
      final cur = RentPayment.fromMap(rows.first);
      final paid = cur.amountPaid + amount;
      final status = paid >= cur.amountDue
          ? PaymentStatus.paid
          : (paid > 0 ? PaymentStatus.partial : PaymentStatus.unpaid);
      await txn.update(
        'rent_payments',
        {
          'amount_paid': paid,
          'payment_date': isoDate(date),
          'payment_method': method,
          'status': status.name.toUpperCase(),
        },
        where: 'id = ?',
        whereArgs: [paymentId],
      );
    });
    _notify();
  }

  Future<void> resetPayment(int paymentId) async {
    final d = await db;
    await d.update(
      'rent_payments',
      {
        'amount_paid': 0.0,
        'payment_date': null,
        'payment_method': null,
        'status': 'UNPAID',
      },
      where: 'id = ?',
      whereArgs: [paymentId],
    );
    _notify();
  }

  // ------------------------------------------------------------- expenses

  Future<List<Expense>> getExpensesByPeriod(int month, int year,
      {int? apartmentId}) {
    return getExpensesInRange(
        DateTime(year, month, 1), DateTime(year, month + 1, 0),
        apartmentId: apartmentId);
  }

  Future<List<Expense>> getExpensesInRange(DateTime start, DateTime end,
      {int? apartmentId}) async {
    final d = await db;
    final rows = await d.query('expenses',
        where: 'expense_date BETWEEN ? AND ?'
            '${apartmentId != null ? ' AND apartment_id = ?' : ''}',
        whereArgs: [
          isoDate(start),
          isoDate(end),
          if (apartmentId != null) apartmentId,
        ],
        orderBy: 'expense_date DESC, id DESC');
    return rows.map(Expense.fromMap).toList();
  }

  Future<int> insertExpense(Expense e) async {
    final d = await db;
    final id = await d.insert('expenses', e.toMap());
    _notify();
    return id;
  }

  Future<void> updateExpense(Expense e) async {
    final d = await db;
    await d.update('expenses', e.toMap(), where: 'id = ?', whereArgs: [e.id]);
    _notify();
  }

  Future<void> deleteExpense(int id) async {
    final d = await db;
    await d.delete('expenses', where: 'id = ?', whereArgs: [id]);
    _notify();
  }
}

double clampPositive(double v) => max(0, v);
