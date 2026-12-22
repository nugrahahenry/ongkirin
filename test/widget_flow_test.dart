import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:ongkirin/core/config/app_config.dart';
import 'package:ongkirin/core/storage/location_history_storage.dart';
import 'package:ongkirin/data/models/location_reference.dart';
import 'package:ongkirin/data/models/shipping_option.dart';
import 'package:ongkirin/data/services/rajaongkir_service.dart';
import 'package:ongkirin/features/calculator/calculator_controller.dart';
import 'package:ongkirin/features/calculator/home_screen.dart';
import 'package:ongkirin/features/location_search/location_search_sheet.dart';
import 'package:ongkirin/features/result/result_screen.dart';

void main() {
  testWidgets(
    'weight chips sync field, summary, API request, and result screen',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = _FakeApiClient();
      final service = RajaOngkirService(
        client: client,
        baseUrl: 'https://example.test/api/v1',
      );
      final controller =
          CalculatorController(
              service: service,
              locationHistoryStorage: _MemoryHistoryStorage(),
            )
            ..apiKey = 'test-key'
            ..setOrigin(
              const LocationReference(
                id: 101,
                name: 'Gambir',
                hierarchyLabel: 'Gambir, Jakarta Pusat, DKI Jakarta',
              ),
            )
            ..setDestination(
              const LocationReference(
                id: 202,
                name: 'Coblong',
                hierarchyLabel: 'Coblong, Bandung, Jawa Barat',
              ),
            )
            ..setCourier(AppConfig.courierOptions[1]); // JNE

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(controller: controller, onOpenApiSetup: () {}),
        ),
      );

      final weightField = find.byType(TextField);

      await tester.tap(find.text('250 g'));
      await tester.pump();
      expect(tester.widget<TextField>(weightField).controller!.text, '1.25');
      expect(controller.weightUnit, 'kg');
      expect(find.textContaining('Berat 1250 gram'), findsOneWidget);

      await tester.tap(find.text('250 g'));
      await tester.pump();
      expect(tester.widget<TextField>(weightField).controller!.text, '1.5');
      expect(controller.weightUnit, 'kg');
      expect(find.textContaining('Berat 1500 gram'), findsOneWidget);

      await tester.tap(find.text('1 kg'));
      await tester.pump();
      expect(tester.widget<TextField>(weightField).controller!.text, '2.5');
      expect(controller.weightUnit, 'kg');
      expect(find.textContaining('Berat 2500 gram'), findsOneWidget);

      await tester.tap(find.text('2 kg'));
      await tester.pump();
      expect(tester.widget<TextField>(weightField).controller!.text, '4.5');
      expect(controller.weightUnit, 'kg');
      expect(find.textContaining('Berat 4500 gram'), findsOneWidget);

      final submitButton = find.widgetWithText(
        FilledButton,
        'Hitung Ongkos Kirim',
      );
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(client.capturedWeights, ['4500']);
      expect(find.text('Hasil Ongkos Kirim'), findsOneWidget);
      expect(find.text('4500 g'), findsOneWidget);

      controller.dispose();
    },
  );

  testWidgets('ResultScreen filters by courier, cheapest, and fastest', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller =
        CalculatorController(locationHistoryStorage: _MemoryHistoryStorage())
          ..origin = const LocationReference(
            id: 1,
            name: 'Jakarta',
            hierarchyLabel: 'Jakarta',
          )
          ..destination = const LocationReference(
            id: 2,
            name: 'Bandung',
            hierarchyLabel: 'Bandung',
          )
          ..weightText = '1'
          ..weightUnit = 'kg'
          ..status = CalculationStatus.success
          ..options = const [
            ShippingOption(
              courierName: 'JNE',
              courierCode: 'jne',
              service: 'OKE',
              description: 'Ekonomis',
              cost: 10000,
              etd: '3-5 hari',
            ),
            ShippingOption(
              courierName: 'JNE',
              courierCode: 'jne',
              service: 'YES',
              description: 'Yakin Esok Sampai',
              cost: 28000,
              etd: '1-1 hari',
            ),
            ShippingOption(
              courierName: 'SiCepat',
              courierCode: 'sicepat',
              service: 'BEST',
              description: 'Besok Sampai Tujuan',
              cost: 19000,
              etd: '1-2 hari',
            ),
          ];

    await tester.pumpWidget(
      MaterialApp(home: ResultScreen(controller: controller)),
    );

    expect(find.text('3 layanan · semua kurir'), findsOneWidget);
    expect(find.text('JNE · OKE'), findsOneWidget);
    expect(find.text('JNE · YES'), findsOneWidget);
    expect(find.text('SiCepat · BEST'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('JNE · OKE')).dy,
      lessThan(tester.getTopLeft(find.text('JNE · YES')).dy),
    );
    expect(
      tester.getTopLeft(find.text('JNE · YES')).dy,
      lessThan(tester.getTopLeft(find.text('SiCepat · BEST')).dy),
    );

    await tester.tap(find.text('Termurah').first);
    await tester.pump();
    expect(find.text('3 layanan · semua kurir'), findsOneWidget);
    expect(find.text('JNE · OKE'), findsOneWidget);
    expect(find.text('JNE · YES'), findsOneWidget);
    expect(find.text('SiCepat · BEST'), findsOneWidget);
    expect(find.text('Pilihan termurah'), findsOneWidget);

    await tester.tap(find.text('Tercepat').first);
    await tester.pump();
    expect(find.text('3 layanan · semua kurir'), findsOneWidget);
    expect(find.text('JNE · YES'), findsOneWidget);
    expect(find.text('SiCepat · BEST'), findsOneWidget);
    expect(find.text('JNE · OKE'), findsOneWidget);
    expect(find.text('Pilihan tercepat'), findsOneWidget);

    await tester.tap(find.text('Semua hasil').first);
    await tester.pump();
    expect(find.text('3 layanan · semua kurir'), findsOneWidget);

    final courierDropdown = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(courierDropdown);
    await tester.tap(courierDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('SiCepat').last);
    await tester.pumpAndSettle();

    expect(find.text('1 layanan · SiCepat'), findsOneWidget);
    expect(find.text('SiCepat · BEST'), findsOneWidget);
    expect(find.text('JNE · OKE'), findsNothing);

    controller.dispose();
  });

  testWidgets(
    'LocationSearchSheet keeps manual search working when auto location fails',
    (tester) async {
      final client = _FakeApiClient();
      final service = RajaOngkirService(
        client: client,
        baseUrl: 'https://example.test/api/v1',
      );
      LocationReference? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  selected = await showModalBottomSheet<LocationReference>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => LocationSearchSheet(
                      apiKey: 'test-key',
                      service: service,
                      title: 'Pilih kota asal',
                      onUseCurrentLocation: () async {
                        throw StateError(
                          'Izin lokasi ditolak. Cari asal secara manual.',
                        );
                      },
                    ),
                  );
                },
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Gunakan lokasi saya'));
      await tester.pumpAndSettle();

      expect(find.text('Izinkan akses lokasi?'), findsOneWidget);
      await tester.ensureVisible(find.text('Izinkan lokasi'));
      await tester.tap(find.text('Izinkan lokasi'));
      await tester.pumpAndSettle();

      expect(
        find.text('Izin lokasi ditolak. Cari asal secara manual.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'Bandung');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Coblong'), findsOneWidget);
      await tester.tap(find.text('Coblong'));
      await tester.pumpAndSettle();

      expect(selected?.id, 202);
      expect(selected?.name, 'Coblong');

      service.close();
    },
  );
}

class _FakeApiClient extends http.BaseClient {
  final capturedWeights = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.endsWith('/destination/domestic-destination')) {
      return _jsonResponse(request, {
        'meta': {'message': 'Success', 'code': 200, 'status': 'success'},
        'data': [
          {
            'id': 202,
            'subdistrict_name': 'Coblong',
            'city_name': 'Bandung',
            'province_name': 'Jawa Barat',
          },
        ],
      });
    }

    final body = await request.finalize().bytesToString();
    final params = Uri.splitQueryString(body);
    capturedWeights.add(params['weight'] ?? '');
    return _jsonResponse(request, {
      'meta': {'message': 'Success', 'code': 200, 'status': 'success'},
      'data': [
        {
          'name': 'JNE',
          'code': 'jne',
          'service': 'REG',
          'description': 'Layanan reguler',
          'cost': 18000,
          'etd': '2-3',
        },
      ],
    });
  }

  http.StreamedResponse _jsonResponse(
    http.BaseRequest request,
    Map<String, dynamic> payload,
  ) {
    final bytes = utf8.encode(jsonEncode(payload));
    return http.StreamedResponse(
      Stream.value(bytes),
      200,
      request: request,
      headers: {'content-type': 'application/json'},
    );
  }
}

class _MemoryHistoryStorage extends LocationHistoryStorage {
  List<LocationReference> _items = const [];

  @override
  Future<List<LocationReference>> read() async => _items;

  @override
  Future<void> write(List<LocationReference> locations) async {
    _items = locations;
  }
}
