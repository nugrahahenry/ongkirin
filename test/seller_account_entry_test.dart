import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/models/user_profile.dart';
import 'package:ongkirin/data/repositories/address_repository.dart';
import 'package:ongkirin/data/repositories/seller_repository.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/account/account_controller.dart';
import 'package:ongkirin/features/account/account_screen.dart';
import 'package:ongkirin/features/addresses/address_controller.dart';
import 'package:ongkirin/features/calculator/calculator_controller.dart';

class _Account extends SupabaseRestService {
  _Account()
    : super(
        client: MockClient((req) async {
          expect(req.url.path, '/functions/v1/seller-applications-v1');
          expect(jsonDecode(req.body), {'operation': 'STATUS'});
          return http.Response(
            jsonEncode({
              'schema_version': 1,
              'operation': 'STATUS',
              'scope_label': 'isolated_demo',
              'as_of': '2026-12-31T12:00:00Z',
              'data_status': 'ready',
              'data': {'state': 'none', 'application_id': null, 'reason': null},
            }),
            200,
          );
        }),
      );

  @override
  SupabaseSession get session =>
      const SupabaseSession(accessToken: 'fixture', userId: 'buyer');
  @override
  Future<UserProfile> fetchProfile() async =>
      throw StateError('Profile not available');
}

void main() {
  testWidgets(
    'consumer Account entry is gated and opens with a signed-in session even without profile reads',
    (tester) async {
      final service = _Account();
      final controller = AccountController(service: service);
      final addresses = AddressController(
        repository: SupabaseAddressRepository(service: service),
      );
      final calculator = CalculatorController();
      addTearDown(service.close);
      addTearDown(controller.dispose);
      addTearDown(addresses.dispose);
      addTearDown(calculator.dispose);
      await tester.binding.setSurfaceSize(const Size(390, 1450));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: AccountScreen(
            service: service,
            controller: controller,
            addressController: addresses,
            calculatorController: calculator,
            onOpenOrders: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final entry = find.text('Akun seller');
      if (SellerRepository.featureEnabled &&
          SupabaseConfig.projectUrl == SellerRepository.localOrigin) {
        await tester.ensureVisible(entry);
        await tester.tap(entry);
        await tester.pumpAndSettle();
        expect(find.text('Daftar sebagai seller'), findsOneWidget);
      } else {
        expect(entry, findsNothing);
      }
    },
  );
}
