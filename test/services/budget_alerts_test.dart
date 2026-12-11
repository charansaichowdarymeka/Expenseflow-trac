import 'package:expensetracker/db/database_helper.dart';
import 'package:expensetracker/models/transaction.dart';
import 'package:expensetracker/services/budget_alerts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase.instance;

  setUpAll(setUpTestDatabase);
  setUp(resetTestDatabase);

  Future<void> spend(double amount, String category, {DateTime? on, TransactionType type = TransactionType.expense}) =>
      db.insertTransaction(TransactionInput(
        amount: amount,
        type: type,
        category: category,
        date: (on ?? DateTime.now()).toIso8601String(),
      ));

  test('currentMonthKey zero-pads the month', () {
    expect(currentMonthKey(DateTime(2026, 3, 9)), '2026-03');
    expect(currentMonthKey(DateTime(2026, 12, 31)), '2026-12');
  });

  test('no alert without a budget', () async {
    await spend(500, 'food');
    expect(await checkBudgetAlert('food'), isNull);
  });

  test('no alert below 50%', () async {
    await db.setBudget('food', 100);
    await spend(49.99, 'food');
    expect(await checkBudgetAlert('food'), isNull);
  });

  test('alerts at the highest threshold crossed, once per threshold', () async {
    await db.setBudget('food', 100);
    await spend(80, 'food');

    final first = await checkBudgetAlert('food');
    expect(first, isNotNull);
    expect(first!.$1, contains('75%'));
    expect(await checkBudgetAlert('food'), isNull, reason: 'same threshold should not alert twice');

    await spend(25, 'food');
    final exceeded = await checkBudgetAlert('food');
    expect(exceeded!.$1, contains('exceeded'));
    expect(exceeded.$2, contains(r'$105.00'));
  });

  test('ignores income and other months', () async {
    await db.setBudget('food', 100);
    await spend(90, 'food', type: TransactionType.income);
    final now = DateTime.now();
    await spend(90, 'food', on: DateTime(now.year, now.month - 1, 15));

    expect(await checkBudgetAlert('food'), isNull);
  });

  test('alert is saved as an in-app notification', () async {
    await db.setBudget('food', 100);
    await spend(100, 'food');
    await checkBudgetAlert('food');

    final notifications = await db.getNotifications();
    expect(notifications, hasLength(1));
  });
}
