import 'dart:async';

import 'package:expensetracker/db/database_helper.dart';
import 'package:expensetracker/providers/premium_provider.dart';
import 'package:expensetracker/services/billing_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../helpers/test_db.dart';

class FakeBilling implements BillingService {
  FakeBilling({this.available = true, this.activeOnPlay});

  final bool available;
  final bool? activeOnPlay;
  final _purchases = StreamController<List<PurchaseDetails>>.broadcast();

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _purchases.stream;
  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<ProductDetails?> loadProduct() async => null;
  @override
  Future<bool?> hasActiveSubscription() async => activeOnPlay;
  @override
  Future<void> buy(ProductDetails product) async {}
  @override
  Future<void> restorePurchases() async {}
  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}
}

// isPremium is always true in debug builds (which tests are), so these check
// the stored status that release builds use.
void main() {
  final db = AppDatabase.instance;

  setUpAll(setUpTestDatabase);
  setUp(() async {
    await resetTestDatabase();
    await db.setPremiumStatus(active: true, productId: kPremiumSubscriptionId, purchaseToken: 'token');
  });

  Future<bool> storedActive() async => (await db.getPremiumStatus()).active;

  test('turns premium off when Play reports no active subscription', () async {
    await PremiumProvider(billing: FakeBilling(activeOnPlay: false)).ready;
    expect(await storedActive(), isFalse);
  });

  test('keeps premium when Play confirms the subscription', () async {
    await PremiumProvider(billing: FakeBilling(activeOnPlay: true)).ready;
    expect(await storedActive(), isTrue);
  });

  test('keeps premium when Play cannot be asked (offline or not Android)', () async {
    await PremiumProvider(billing: FakeBilling(activeOnPlay: null)).ready;
    expect(await storedActive(), isTrue);
  });

  test('keeps premium when billing is unavailable', () async {
    await PremiumProvider(billing: FakeBilling(available: false, activeOnPlay: false)).ready;
    expect(await storedActive(), isTrue);
  });
}
