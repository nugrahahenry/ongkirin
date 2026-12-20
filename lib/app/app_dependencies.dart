import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/services/supabase_rest_service.dart';
import '../features/calculator/calculator_controller.dart';
import '../features/commerce/commerce_controller.dart';

class AppDependencies {
  final SupabaseRestService supabase;
  final CalculatorController calculator;
  final CommerceController commerce;

  AppDependencies._({
    required this.supabase,
    required this.calculator,
    required this.commerce,
  });

  factory AppDependencies.compose({SupabaseClient? authClient}) {
    final service = SupabaseRestService(authClient: authClient);
    return AppDependencies._(
      supabase: service,
      calculator: CalculatorController(),
      commerce: CommerceController(service: service),
    );
  }

  void dispose() {
    calculator.dispose();
    commerce.dispose();
    supabase.close();
  }
}
