import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/services/supabase_rest_service.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/repositories/supabase_catalog_repository.dart';
import '../features/calculator/calculator_controller.dart';
import '../features/catalog/catalog_controller.dart';
import '../features/commerce/commerce_controller.dart';

class AppDependencies {
  final SupabaseRestService supabase;
  final CalculatorController calculator;
  final CatalogController catalog;
  final CommerceController commerce;

  AppDependencies._({
    required this.supabase,
    required this.calculator,
    required this.catalog,
    required this.commerce,
  });

  factory AppDependencies.compose({SupabaseClient? authClient}) {
    final service = SupabaseRestService(authClient: authClient);
    final CatalogRepository catalogRepository = SupabaseCatalogRepository(
      service: service,
    );
    return AppDependencies._(
      supabase: service,
      calculator: CalculatorController(),
      catalog: CatalogController(repository: catalogRepository),
      commerce: CommerceController(service: service),
    );
  }

  void dispose() {
    calculator.dispose();
    catalog.dispose();
    commerce.dispose();
    supabase.close();
  }
}
