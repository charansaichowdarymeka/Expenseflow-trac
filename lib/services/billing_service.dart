import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// Product ID for the premium subscription. Must match exactly the
/// subscription created in Play Console (Monetize > Products > Subscriptions).
const String kPremiumSubscriptionId = 'premium_monthly';

class BillingService {
  final InAppPurchase _iap = InAppPurchase.instance;

  Stream<List<PurchaseDetails>> get purchaseStream => _iap.purchaseStream;

  Future<bool> isAvailable() => _iap.isAvailable();

  Future<ProductDetails?> loadProduct() async {
    final response = await _iap.queryProductDetails({kPremiumSubscriptionId});
    if (response.error != null || response.productDetails.isEmpty) return null;
    return response.productDetails.first;
  }

  Future<void> buy(ProductDetails product) {
    final purchaseParam = PurchaseParam(productDetails: product);
    return _iap.buyNonConsumable(purchaseParam: purchaseParam);
  }

  Future<void> restorePurchases() => _iap.restorePurchases();

  /// Asks Google Play whether the premium subscription is currently active.
  ///
  /// Play only returns subscriptions that haven't expired, so a cancelled or
  /// refunded subscription comes back as `false` once its paid period ends.
  /// Returns `null` when the answer is unknown (not Android, or Play couldn't
  /// be reached), in which case callers should keep the last known state.
  Future<bool?> hasActiveSubscription() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final addition = _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      final response = await addition.queryPastPurchases();
      if (response.error != null) return null;
      return response.pastPurchases.any(
        (p) => p.productID == kPremiumSubscriptionId && p.status == PurchaseStatus.purchased,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> completePurchase(PurchaseDetails purchase) {
    if (!purchase.pendingCompletePurchase) return Future.value();
    return _iap.completePurchase(purchase);
  }
}
