import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models.dart';
import 'financial_calculator.dart';

class TranscriptGenerator {
  final _calc = FinancialCalculator();
  final _num = NumberFormat('#,##0.00');
  final _date = DateFormat('d MMM yyyy');

  String _period(RentPayment p) =>
      DateFormat('MMM yyyy').format(DateTime(p.billingYear, p.billingMonth));

  String _statusLabel(PaymentStatus s) =>
      s == PaymentStatus.paid ? 'Paid' : (s == PaymentStatus.partial ? 'Partial' : 'Unpaid');

  Future<File> generatePdfTranscript({
    required DateTime start,
    required DateTime end,
    required List<RentPayment> payments,
    required List<Expense> expenses,
    required Map<int, Apartment> apartments,
    required Map<int, Resident> residents,
    String scope = 'All units',
  }) async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
    final logoBytes = (await rootBundle.load('assets/logo/logo.png')).buffer.asUint8List();
    final logo = pw.MemoryImage(logoBytes);

    final income = _calc.calculateTotalIncome(payments);
    final spent = _calc.calculateTotalExpenses(expenses);
    final net = income - spent;
    final blue = PdfColor.fromHex('#2B4FD0');
    final teal = PdfColor.fromHex('#26C6B0');
    final ink = PdfColor.fromHex('#141C2B');

    pw.Widget box(String label, String value, PdfColor c) => pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(10),
            margin: const pw.EdgeInsets.only(right: 8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: c, width: 1.2),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
              pw.SizedBox(height: 4),
              pw.Text(value, style: pw.TextStyle(fontSize: 13, font: bold)),
            ]),
          ),
        );

    String unitOf(int id) => apartments[id]?.label ?? '-';
    String nameOf(int id) => residents[id]?.fullName ?? '-';

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${ctx.pageNumber} / ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8)),
        ),
        build: (ctx) => [
          pw.Row(children: [
            pw.Image(logo, width: 44, height: 44),
            pw.SizedBox(width: 12),
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('Financial Transcript',
                  style: pw.TextStyle(fontSize: 20, font: bold, color: ink)),
              pw.Text('${_date.format(start)} - ${_date.format(end)}   |   $scope',
                  style: const pw.TextStyle(fontSize: 10)),
            ]),
          ]),
          pw.SizedBox(height: 16),
          pw.Row(children: [
            box('Rent collected', 'EGP ${_num.format(income)}', teal),
            box('Expenses', 'EGP ${_num.format(spent)}', PdfColor.fromHex('#D1434F')),
            box('Net gain', 'EGP ${_num.format(net)}', blue),
          ]),
          pw.SizedBox(height: 18),
          pw.Text('Rent payments', style: pw.TextStyle(fontSize: 13, font: bold)),
          pw.SizedBox(height: 6),
          payments.isEmpty
              ? pw.Text('No rent records in this range.')
              : pw.TableHelper.fromTextArray(
                  headers: ['Period', 'Unit', 'Resident', 'Due', 'Paid', 'Status', 'Paid on', 'Method'],
                  data: [
                    for (final r in payments)
                      [
                        _period(r),
                        unitOf(r.apartmentId),
                        nameOf(r.residentId),
                        _num.format(r.amountDue),
                        _num.format(r.amountPaid),
                        _statusLabel(r.status),
                        r.paymentDate == null ? '-' : _date.format(r.paymentDate!),
                        r.paymentMethod ?? '-',
                      ],
                  ],
                  headerStyle: pw.TextStyle(color: PdfColors.white, fontSize: 8, font: bold),
                  headerDecoration: pw.BoxDecoration(color: blue),
                  cellStyle: const pw.TextStyle(fontSize: 8),
                  cellAlignments: {
                    3: pw.Alignment.centerRight,
                    4: pw.Alignment.centerRight,
                  },
                  rowDecoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300))),
                ),
          pw.SizedBox(height: 18),
          pw.Text('Expenses', style: pw.TextStyle(fontSize: 13, font: bold)),
          pw.SizedBox(height: 6),
          expenses.isEmpty
              ? pw.Text('No expenses in this range.')
              : pw.TableHelper.fromTextArray(
                  headers: ['Date', 'Unit', 'Category', 'Details', 'Amount'],
                  data: [
                    for (final e in expenses)
                      [
                        _date.format(e.expenseDate),
                        e.apartmentId == null ? 'Whole building' : unitOf(e.apartmentId!),
                        e.category,
                        [e.description, e.receiptNote]
                            .where((s) => s != null && s.isNotEmpty)
                            .join(' - '),
                        _num.format(e.amount),
                      ],
                  ],
                  headerStyle: pw.TextStyle(color: PdfColors.white, fontSize: 8, font: bold),
                  headerDecoration: pw.BoxDecoration(color: blue),
                  cellStyle: const pw.TextStyle(fontSize: 8),
                  cellAlignments: {4: pw.Alignment.centerRight},
                  rowDecoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300))),
                ),
          pw.SizedBox(height: 18),
          pw.Divider(color: blue),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
            pw.Text('Net gain:  EGP ${_num.format(net)}',
                style: pw.TextStyle(fontSize: 14, font: bold, color: blue)),
          ]),
        ],
      ),
    );
    return _save('RentTranscript_${_stamp()}.pdf', await doc.save());
  }

  Future<File> generateCsvTranscript({
    required DateTime start,
    required DateTime end,
    required List<RentPayment> payments,
    required List<Expense> expenses,
    required Map<int, Apartment> apartments,
    required Map<int, Resident> residents,
    String scope = 'All units',
  }) async {
    String q(Object? v) {
      final s = (v ?? '').toString();
      return (s.contains(',') || s.contains('"') || s.contains('\n'))
          ? '"${s.replaceAll('"', '""')}"'
          : s;
    }

    String row(List<Object?> c) => c.map(q).join(',');
    final income = _calc.calculateTotalIncome(payments);
    final spent = _calc.calculateTotalExpenses(expenses);

    final lines = <String>[
      row(['Financial Transcript', '${isoDate(start)} to ${isoDate(end)}', scope]),
      '',
      row(['RENT PAYMENTS']),
      row(['Period', 'Unit', 'Resident', 'Amount due', 'Amount paid', 'Status', 'Paid on', 'Method']),
      for (final r in payments)
        row([
          _period(r),
          apartments[r.apartmentId]?.label,
          residents[r.residentId]?.fullName,
          r.amountDue,
          r.amountPaid,
          _statusLabel(r.status),
          r.paymentDate == null ? '' : isoDate(r.paymentDate!),
          r.paymentMethod,
        ]),
      '',
      row(['EXPENSES']),
      row(['Date', 'Unit', 'Category', 'Description', 'Receipt note', 'Amount']),
      for (final e in expenses)
        row([
          isoDate(e.expenseDate),
          e.apartmentId == null ? 'Whole building' : apartments[e.apartmentId!]?.label,
          e.category,
          e.description,
          e.receiptNote,
          e.amount,
        ]),
      '',
      row(['SUMMARY']),
      row(['Rent collected', income]),
      row(['Total expenses', spent]),
      row(['Net gain', income - spent]),
    ];
    // UTF-8 BOM so Excel shows Arabic names correctly.
    final bytes = [0xEF, 0xBB, 0xBF, ...utf8.encode(lines.join('\r\n'))];
    return _save('RentTranscript_${_stamp()}.csv', bytes);
  }

  String _stamp() => DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());

  /// Tries the public Downloads folder first, then falls back to app storage.
  Future<File> _save(String name, List<int> bytes) async {
    for (final dir in const ['/storage/emulated/0/Download', '/storage/emulated/0/Downloads']) {
      try {
        final d = Directory(dir);
        if (await d.exists()) {
          final f = File(p.join(d.path, name));
          await f.writeAsBytes(bytes, flush: true);
          return f;
        }
      } catch (_) {}
    }
    final base = (await getExternalStorageDirectory()) ?? await getApplicationDocumentsDirectory();
    final f = File(p.join(base.path, name));
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }
}
