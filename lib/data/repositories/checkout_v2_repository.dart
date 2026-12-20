import '../models/checkout_v2.dart';

/// E6 boundary for the future verified E3 quote adapter.
///
/// There is intentionally no production implementation until the E3 function
/// is deployed and its response contract is verified against the linked
/// project. This prevents a local UI flag from bypassing the transaction gate.
abstract interface class CheckoutV2Repository {
  Future<List<TrustedCourierService>> discoverServices(CheckoutV2Draft draft);

  Future<CheckoutV2Quote> createQuote(
    CheckoutV2Draft draft, {
    required String courierCode,
    required String courierService,
  });
}
