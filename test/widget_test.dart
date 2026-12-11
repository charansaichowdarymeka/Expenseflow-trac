import 'package:flutter_test/flutter_test.dart';

import 'package:expensetracker/main.dart';

import 'helpers/test_db.dart';

void main() {
  setUpAll(setUpTestDatabase);

  testWidgets('App boots and shows the dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(const ExpenseTrackerApp());
    // Database reads are real I/O, so let them finish outside the fake clock.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsOneWidget);
  });
}
