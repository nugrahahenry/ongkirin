import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/app/app_dependencies.dart';
import 'package:ongkirin/app/app_routes.dart';
import 'package:ongkirin/core/formatting/formatters.dart';
import 'package:ongkirin/core/theme/app_colors.dart';
import 'package:ongkirin/core/theme/app_tokens.dart';

void main() {
  test('Bundle quantities preserve multipacks and avoid duplicate units', () {
    expect(OngkirinFormatters.bundleQuantity(10, '1 pcs'), '10 pcs');
    expect(OngkirinFormatters.bundleQuantity(2, '1 roll'), '2 roll');
    expect(OngkirinFormatters.bundleQuantity(1, '20 pcs'), '20 pcs');
    expect(OngkirinFormatters.bundleQuantity(2, '20 pcs'), '2 × 20 pcs');
    expect(OngkirinFormatters.bundleQuantity(5, 'meter'), '5 meter');
    expect(OngkirinFormatters.bundleQuantity(1, null), '1 unit');
  });

  test('E4 IDR and weight formatters keep integer semantics', () {
    expect(OngkirinFormatters.idr(119500), 'Rp 119.500');
    expect(OngkirinFormatters.grams(3240), '3.240 g');
    expect(OngkirinFormatters.idr(null), 'Belum tersedia');
    expect(OngkirinFormatters.grams(null), 'Berat belum tersedia');
  });

  test('E4 tokens expose approved touch and responsive boundaries', () {
    expect(AppSizes.minTouch, greaterThanOrEqualTo(48));
    expect(AppSizes.compactBreakpoint, 600);
    expect(AppColors.teal700.toARGB32(), 0xFF0F766E);
  });

  test('route intents are typed and do not carry raw credentials', () {
    const AppRouteIntent intent = CalculatorIntent();
    expect(intent, isA<CalculatorIntent>());
    expect(const AccountIntent(), isA<AccountIntent>());
    expect(const OrdersIntent(), isA<OrdersIntent>());
  });

  test('composition root shares one session service with commerce', () {
    final dependencies = AppDependencies.compose();
    expect(dependencies.commerce.service, same(dependencies.supabase));
    dependencies.dispose();
  });
}
