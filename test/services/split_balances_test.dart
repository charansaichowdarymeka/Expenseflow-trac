import 'package:expensetracker/db/database_helper.dart';
import 'package:expensetracker/models/split.dart';
import 'package:expensetracker/services/split_balances.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

void main() {
  final db = AppDatabase.instance;

  setUpAll(setUpTestDatabase);
  setUp(resetTestDatabase);

  Future<void> addSplit(String paidBy, Map<String, double> shares) {
    final total = shares.values.fold<double>(0, (a, b) => a + b);
    return db.insertSplit(
      SplitInput(label: 'Dinner', totalAmount: total, paidBy: paidBy, date: '2026-12-01T00:00:00.000'),
      [for (final e in shares.entries) SplitParticipantInput(personId: e.key, shareAmount: e.value)],
    );
  }

  double balanceOf(List<FriendBalance> balances, int id) =>
      balances.firstWhere((b) => b.friendId == id).balance;

  test('friend owes me their share when I paid', () async {
    final alex = await db.insertFriend('Alex');
    await addSplit('me', {'me': 20, '$alex': 30});

    expect(balanceOf(await computeBalances(), alex), 30);
  });

  test('I owe a friend my share when they paid', () async {
    final sam = await db.insertFriend('Sam');
    await addSplit('$sam', {'me': 12.5, '$sam': 12.5});

    expect(balanceOf(await computeBalances(), sam), -12.5);
  });

  test('debts in both directions net out', () async {
    final alex = await db.insertFriend('Alex');
    await addSplit('me', {'me': 10, '$alex': 40});
    await addSplit('$alex', {'me': 15, '$alex': 15});

    expect(balanceOf(await computeBalances(), alex), 25);
  });

  test('friend-to-friend shares do not affect my balances', () async {
    final alex = await db.insertFriend('Alex');
    final sam = await db.insertFriend('Sam');
    await addSplit('$alex', {'$alex': 10, '$sam': 10});

    final balances = await computeBalances();
    expect(balanceOf(balances, alex), 0);
    expect(balanceOf(balances, sam), 0);
  });

  test('friends with no splits show a zero balance', () async {
    final alex = await db.insertFriend('Alex');
    expect(balanceOf(await computeBalances(), alex), 0);
  });

  test('settling up clears only that friend', () async {
    final alex = await db.insertFriend('Alex');
    final sam = await db.insertFriend('Sam');
    await addSplit('me', {'me': 10, '$alex': 10, '$sam': 10});
    await addSplit('$alex', {'me': 5, '$alex': 5});

    await settleWithFriend(alex);

    final balances = await computeBalances();
    expect(balanceOf(balances, alex), 0);
    expect(balanceOf(balances, sam), 10);
  });
}
