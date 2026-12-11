import 'dart:convert';

import 'package:expensetracker/db/database_helper.dart';
import 'package:expensetracker/services/exchange_rate_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/test_db.dart';

void main() {
  final service = ExchangeRateService.instance;
  final db = AppDatabase.instance;

  setUpAll(setUpTestDatabase);
  setUp(resetTestDatabase);

  Future<T> withHttp<T>(MockClientHandler handler, Future<T> Function() body) =>
      http.runWithClient(body, () => MockClient(handler));

  Future<http.Response> offline(http.Request _) async => throw http.ClientException('offline');

  test('same currency is always 1', () async {
    expect(await withHttp(offline, () => service.getRate('USD', 'USD')), 1.0);
  });

  test('uses the live rate and caches the table', () async {
    final rate = await withHttp(
      (req) async {
        expect(req.url.path, endsWith('/USD'));
        return http.Response(jsonEncode({'result': 'success', 'rates': {'USD': 1, 'EUR': 0.9, 'INR': 83}}), 200);
      },
      () => service.getRate('USD', 'EUR'),
    );
    expect(rate, 0.9);

    final cached = await db.getCachedExchangeRates();
    expect(cached!.base, 'USD');
    expect(cached.rates['INR'], 83);
  });

  test('falls back to cross rates from the cache when offline', () async {
    await db.cacheExchangeRates('USD', {'EUR': 0.8, 'INR': 80});

    expect(await withHttp(offline, () => service.getRate('EUR', 'INR')), closeTo(100, 1e-9));
    expect(await withHttp(offline, () => service.getRate('INR', 'USD')), closeTo(1 / 80, 1e-12));
  });

  test('falls back to the cache on an API error response', () async {
    await db.cacheExchangeRates('USD', {'EUR': 0.8});
    final rate = await withHttp(
      (_) async => http.Response(jsonEncode({'result': 'error'}), 200),
      () => service.getRate('USD', 'EUR'),
    );
    expect(rate, 0.8);
  });

  test('throws when offline with no usable cache', () async {
    await db.cacheExchangeRates('USD', {'EUR': 0.8});
    expect(
      withHttp(offline, () => service.getRate('USD', 'JPY')),
      throwsA(isA<ExchangeRateException>()),
    );
  });

  test('convertAllAmounts rescales stored money and rounds to cents', () async {
    await db.setBudget('food', 100);
    await db.convertAllAmounts(0.333);
    final budget = (await db.getBudgets()).single;
    expect(budget.monthlyLimit, 33.3);
  });
}
