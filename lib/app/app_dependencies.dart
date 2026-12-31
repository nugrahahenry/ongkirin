import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/services/supabase_rest_service.dart';
import '../data/services/marketing_visits.dart';
import '../data/repositories/address_repository.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/repositories/orders_repository.dart';
import '../data/repositories/payment_repository.dart';
import '../data/repositories/checkout_v2_repository.dart';
import '../data/repositories/supabase_checkout_v2_repository.dart';
import '../data/repositories/supabase_catalog_repository.dart';
import '../features/account/account_controller.dart';
import '../features/addresses/address_controller.dart';
import '../features/calculator/calculator_controller.dart';
import '../features/catalog/catalog_controller.dart';
import '../features/commerce/commerce_controller.dart';
import '../features/orders/orders_controller.dart';
import '../features/payment/payment_controller.dart';
import '../features/checkout/checkout_v2_controller.dart';
import '../core/config/supabase_config.dart';

class AppDependencies {
  final SupabaseRestService supabase;
  final CalculatorController calculator;
  final CatalogController catalog;
  final CommerceController commerce;
  final OrdersController orders;
  final AddressController addresses;
  final AccountController account;
  final PaymentController payment;
  final CheckoutV2Controller checkoutV2;

  AppDependencies._({
    required this.supabase,
    required this.calculator,
    required this.catalog,
    required this.commerce,
    required this.orders,
    required this.addresses,
    required this.account,
    required this.payment,
    required this.checkoutV2,
  });

  factory AppDependencies.compose({SupabaseClient? authClient}) {
    final service = SupabaseRestService(authClient: authClient);
    final CatalogRepository catalogRepository = SupabaseCatalogRepository(
      service: service,
    );
    final orders = OrdersController(
      repository: SupabaseOrdersRepository(service: service),
    );
    final addresses = AddressController(
      repository: SupabaseAddressRepository(service: service),
    );
    final CheckoutV2Repository checkoutRepository =
        SupabaseCheckoutV2Repository(service: service);
    return AppDependencies._(
      supabase: service,
      calculator: CalculatorController(),
      catalog: CatalogController(repository: catalogRepository),
      commerce: CommerceController(
        service: service,
        visits:
            SupabaseConfig.hostedMarketing ||
                (!SupabaseConfig.hostedBuild &&
                    const bool.fromEnvironment('ONGKIRIN_MARKETING_LOCAL') &&
                    SupabaseConfig.projectUrl == MarketingVisits.localOrigin)
            ? MarketingVisits(
                enabled: true,
                origin: SupabaseConfig.projectUrl,
                client: service.client,
                accessToken: () => service.session?.accessToken,
              )
            : null,
      ),
      orders: orders,
      addresses: addresses,
      account: AccountController(service: service),
      payment: PaymentController(
        repository: SupabasePaymentRepository(service: service),
        enabled: SupabaseConfig.e7PaymentSandboxEnabled,
      ),
      checkoutV2: CheckoutV2Controller(repository: checkoutRepository),
    );
  }

  void dispose() {
    calculator.dispose();
    catalog.dispose();
    commerce.visits?.reset();
    commerce.dispose();
    orders.dispose();
    addresses.dispose();
    account.dispose();
    payment.dispose();
    checkoutV2.dispose();
    supabase.close();
  }
}
