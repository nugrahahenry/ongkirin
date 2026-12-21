import '../models/checkout_v2.dart';
import '../services/supabase_rest_service.dart';
import 'checkout_v2_repository.dart';

/// Adapter for the E3 server-authoritative quote contract.
///
/// The adapter remains behind `ONGKIRIN_E3_TRANSACTIONS_ENABLED`. The Edge
/// Function and active demo store still need linked-project verification before
/// the flag can be enabled for a demo build.
class SupabaseCheckoutV2Repository implements CheckoutV2Repository {
  final SupabaseRestService service;

  const SupabaseCheckoutV2Repository({required this.service});

  @override
  Future<List<TrustedCourierService>> discoverServices(CheckoutV2Draft draft) =>
      service.discoverCheckoutServicesV2(draft);

  @override
  Future<CheckoutV2Quote> createQuote(
    CheckoutV2Draft draft, {
    required String courierCode,
    required String courierService,
  }) {
    final next = CheckoutV2Draft(
      source: draft.source,
      addressId: draft.addressId,
      storeId: draft.storeId,
      lines: draft.lines,
      courierCode: courierCode,
      courierService: courierService,
    );
    return service.createCheckoutQuoteV2(next);
  }
}
