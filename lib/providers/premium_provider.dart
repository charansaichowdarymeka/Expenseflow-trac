import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../db/database_helper.dart';
import '../services/billing_service.dart';

class PremiumProvider extends ChangeNotifier {
  final BillingService _billing;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool _isPremium = false;
  bool _loading = true;
  bool _purchasePending = false;
  String? _error;
  ProductDetails? _product;

  PremiumProvider({BillingService? billing}) : _billing = billing ?? BillingService() {
    ready = _init();
  }

  /// Completes once startup (saved state, billing and the Play re-check) is done.
  late final Future<void> ready;

  // Debug builds always report premium so features can be tested without going
  // through real Play Store billing. Never true in release/profile builds.
  bool get isPremium => kDebugMode || _isPremium;
  bool get loading => _loading;
  bool get purchasePending => _purchasePending;
  String? get error => _error;
  ProductDetails? get product => _product;

  Future<void> _init() async {
    try {
      await AppDatabase.instance.init();
      final saved = await AppDatabase.instance.getPremiumStatus();
      _isPremium = saved.active;
      notifyListeners();

      _subscription = _billing.purchaseStream.listen(_handlePurchaseUpdates, onError: (Object e) {
        debugPrint('Purchase stream error: $e');
      });

      final available = await _billing.isAvailable().timeout(const Duration(seconds: 8), onTimeout: () => false);
      if (available) {
        _product = await _billing.loadProduct().timeout(const Duration(seconds: 8), onTimeout: () => null);
        await _refreshFromPlay();
      }
    } catch (e) {
      debugPrint('Failed to initialize billing: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Turns premium off once Play no longer reports an active subscription
  /// (cancelled and expired, refunded, or revoked). Unknown answers are ignored
  /// so an offline launch never locks a paying user out.
  Future<void> _refreshFromPlay() async {
    if (!_isPremium) return;
    final active = await _billing.hasActiveSubscription().timeout(const Duration(seconds: 8), onTimeout: () => null);
    if (active != false) return;
    _isPremium = false;
    await AppDatabase.instance.setPremiumStatus(active: false);
    notifyListeners();
  }

  Future<void> _handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.productID != kPremiumSubscriptionId) continue;

      switch (purchase.status) {
        case PurchaseStatus.pending:
          _purchasePending = true;
          _error = null;
          notifyListeners();
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _purchasePending = false;
          _isPremium = true;
          _error = null;
          await AppDatabase.instance.setPremiumStatus(
            active: true,
            productId: purchase.productID,
            purchaseToken: purchase.verificationData.serverVerificationData,
          );
          notifyListeners();
          break;
        case PurchaseStatus.error:
          _purchasePending = false;
          _error = purchase.error?.message ?? 'Purchase failed.';
          notifyListeners();
          break;
        case PurchaseStatus.canceled:
          _purchasePending = false;
          notifyListeners();
          break;
      }

      await _billing.completePurchase(purchase);
    }
  }

  Future<void> buy() async {
    final product = _product;
    if (product == null) {
      _error = "Premium isn't available to purchase right now.";
      notifyListeners();
      return;
    }
    _error = null;
    await _billing.buy(product);
  }

  Future<void> restore() => _billing.restorePurchases();

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
