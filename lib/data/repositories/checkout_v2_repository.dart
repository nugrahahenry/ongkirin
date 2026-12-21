import '../models/checkout_v2.dart';

/// Boundary for the E3 server-authoritative quote adapter.
///
/// Implementations must remain behind the transaction feature gate until the
/// linked function and active demo store are verified.
abstract interface class CheckoutV2Repository {
  Future<List<TrustedCourierService>> discoverServices(CheckoutV2Draft draft);

  Future<CheckoutV2Quote> createQuote(
    CheckoutV2Draft draft, {
    required String courierCode,
    required String courierService,
  });
}
