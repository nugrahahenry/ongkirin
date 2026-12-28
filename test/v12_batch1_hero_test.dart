import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ongkirin/core/storage/location_history_storage.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/data/models/address_draft.dart';
import 'package:ongkirin/data/models/location_reference.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/models/user_address.dart';
import 'package:ongkirin/data/models/user_profile.dart';
import 'package:ongkirin/data/repositories/address_repository.dart';
import 'package:ongkirin/data/services/rajaongkir_service.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/account/account_controller.dart';
import 'package:ongkirin/features/account/account_screen.dart';
import 'package:ongkirin/features/addresses/address_controller.dart';
import 'package:ongkirin/features/auth/auth_screen.dart';
import 'package:ongkirin/features/calculator/calculator_controller.dart';
import 'package:ongkirin/features/calculator/home_screen.dart';

void main() {
  const viewports = <Size>[
    Size(1440, 900),
    Size(768, 1024),
    Size(430, 932),
    Size(390, 844),
    Size(320, 844),
  ];

  testWidgets('AuthScreen renders rin-auth asset and hides art at 200% scale', (
    tester,
  ) async {
    final service = SupabaseRestService();
    addTearDown(service.close);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final size in viewports) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(size.width <= 320 ? 2.0 : 1.0),
            ),
            child: AuthScreen(service: service),
          ),
        ),
      );
      await tester.pump();
      if (size.width <= 320) {
        expect(find.byKey(const ValueKey('rin-auth-artwork')), findsNothing);
      } else {
        expect(find.byKey(const ValueKey('rin-auth-artwork')), findsOneWidget);
      }
      expect(tester.takeException(), isNull, reason: 'Auth overflow at $size');
    }
  });

  testWidgets(
    'AccountScreen renders rin-account asset when signed in and hides at 200%',
    (tester) async {
      final service = _SignedInSupabaseStub();
      final accountController = AccountController(service: service)
        ..profile = const UserProfile(
          id: 'u-1',
          fullName: 'Penguji Ongkirin',
          phone: '0800000000',
          role: 'user',
        );
      final addressController = AddressController(
        repository: _EmptyAddressRepository(),
      );
      final calcController = CalculatorController(
        service: RajaOngkirService(
          client: _NoopClient(),
          baseUrl: 'https://example.test/api/v1',
        ),
        locationHistoryStorage: _MemoryHistoryStorage(),
      );
      addTearDown(service.close);
      addTearDown(accountController.dispose);
      addTearDown(addressController.dispose);
      addTearDown(calcController.dispose);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final size in viewports) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(size.width <= 320 ? 2.0 : 1.0),
              ),
              child: AccountScreen(
                service: service,
                controller: accountController,
                addressController: addressController,
                calculatorController: calcController,
                onOpenOrders: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        if (size.width <= 320) {
          expect(
            find.byKey(const ValueKey('rin-account-artwork')),
            findsNothing,
          );
        } else {
          expect(
            find.byKey(const ValueKey('rin-account-artwork')),
            findsOneWidget,
          );
        }
        expect(
          tester.takeException(),
          isNull,
          reason: 'Account overflow at $size',
        );
      }
    },
  );

  testWidgets(
    'HomeScreen renders rin-calculator asset and hides on narrow / 200% scale',
    (tester) async {
      final controller = CalculatorController(
        service: RajaOngkirService(
          client: _NoopClient(),
          baseUrl: 'https://example.test/api/v1',
        ),
        locationHistoryStorage: _MemoryHistoryStorage(),
      );
      addTearDown(controller.dispose);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final size in viewports) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(size.width <= 320 ? 2.0 : 1.0),
              ),
              child: HomeScreen(controller: controller, onOpenApiSetup: () {}),
            ),
          ),
        );
        await tester.pump();
        if (size.width <= 320) {
          expect(
            find.byKey(const ValueKey('rin-calculator-artwork')),
            findsNothing,
          );
        } else {
          expect(
            find.byKey(const ValueKey('rin-calculator-artwork')),
            findsOneWidget,
          );
        }
        expect(
          tester.takeException(),
          isNull,
          reason: 'HomeScreen overflow at $size',
        );
      }
    },
  );
}

class _SignedInSupabaseStub extends SupabaseRestService {
  final _controller = StreamController<SupabaseSession?>.broadcast();
  final _fakeSession = SupabaseSession(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    userId: 'u-1',
    email: 'tester@ongkirin.local',
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  );

  @override
  bool get isSignedIn => true;

  @override
  SupabaseSession? get session => _fakeSession;

  @override
  Stream<SupabaseSession?> get sessionChanges => _controller.stream;

  @override
  Future<UserProfile> fetchProfile() async => const UserProfile(
    id: 'u-1',
    fullName: 'Penguji Ongkirin',
    phone: '0800000000',
    role: 'user',
  );

  @override
  void close() {
    unawaited(_controller.close());
    super.close();
  }
}

class _EmptyAddressRepository implements AddressRepository {
  @override
  Future<UserAddress> createAddress(AddressDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> deleteAddress(String id) => throw UnimplementedError();

  @override
  Future<List<UserAddress>> fetchAddresses() async => const [];

  @override
  Future<UserAddress> setDefaultAddress(String id) =>
      throw UnimplementedError();

  @override
  Future<UserAddress> updateAddress(String id, AddressDraft draft) =>
      throw UnimplementedError();
}

class _NoopClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw UnimplementedError('No network calls expected in widget tests');
  }
}

class _MemoryHistoryStorage extends LocationHistoryStorage {
  @override
  Future<List<LocationReference>> read() async => const [];

  @override
  Future<void> write(List<LocationReference> locations) async {}
}
