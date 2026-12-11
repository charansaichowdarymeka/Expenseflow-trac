import 'package:expensetracker/db/database_helper.dart';
import 'package:expensetracker/models/recurring_expense.dart';
import 'package:expensetracker/services/budget_alerts.dart';
import 'package:expensetracker/services/recurring_expenses_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase.instance;

  setUpAll(setUpTestDatabase);
  setUp(resetTestDatabase);

  Future<int> addRecurring({double amount = 50, int day = 1, int active = 1}) => db.insertRecurringExpense(
        RecurringExpenseInput(
          label: 'Gym',
          amount: amount,
          category: 'health',
          dayOfMonth: day,
          active: active,
          reminderType: ReminderType.subscription,
          remindDaysBefore: 3,
        ),
      );

  test('generates one expense per month once the day has arrived', () async {
    await addRecurring(amount: 42.5, day: 1);

    await runRecurringExpenses();
    await runRecurringExpenses();

    final txns = await db.getTransactions();
    expect(txns, hasLength(1));
    expect(txns.single.amount, 42.5);
    expect(txns.single.notes, 'Gym');
    expect(txns.single.date.substring(0, 7), currentMonthKey());

    final item = (await db.getRecurringExpenses()).firstWhere((r) => r.label == 'Gym');
    expect(item.lastGeneratedMonth, currentMonthKey());
  });

  test('skips inactive items, zero amounts and the seeded defaults', () async {
    await addRecurring(active: 0);
    await addRecurring(amount: 0);

    await runRecurringExpenses();

    expect(await db.getTransactions(), isEmpty);
  });

  test('waits until the day of month', () async {
    await addRecurring(day: 28);

    await runRecurringExpenses();

    expect(await db.getTransactions(), isEmpty);
  }, skip: DateTime.now().day >= 28 ? 'only meaningful before the 28th' : false);
}
