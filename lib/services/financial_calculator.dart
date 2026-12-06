import '../models.dart';

class FinancialCalculator {
  double calculateTotalIncome(List<RentPayment> payments) =>
      payments.fold(0.0, (s, p) => s + p.amountPaid);

  double calculateTotalExpenses(List<Expense> expenses) =>
      expenses.fold(0.0, (s, e) => s + e.amount);

  double calculateOutstanding(List<RentPayment> payments) =>
      payments.fold(0.0, (s, p) => s + p.getRemainingBalance());

  /// Net Gain = sum(collected rent) - sum(logged expenses)
  double calculateNetGain(List<RentPayment> payments, List<Expense> expenses) =>
      calculateTotalIncome(payments) - calculateTotalExpenses(expenses);

  Map<String, double> expensesByCategory(List<Expense> expenses) {
    final map = <String, double>{};
    for (final e in expenses) {
      map[e.category] = (map[e.category] ?? 0) + e.amount;
    }
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in sorted) e.key: e.value};
  }
}
