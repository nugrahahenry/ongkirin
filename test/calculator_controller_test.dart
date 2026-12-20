import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:ongkirin/core/config/app_config.dart';
import 'package:ongkirin/core/storage/location_history_storage.dart';
import 'package:ongkirin/data/models/location_reference.dart';
import 'package:ongkirin/data/services/rajaongkir_service.dart';
import 'package:ongkirin/features/calculator/calculator_controller.dart';

void main() {
  test('weight additions keep displayed value, unit, and grams in sync', () {
    final controller = CalculatorController();

    controller.addWeight(250);
    expect(controller.weightText, '1.25');
    expect(controller.weightUnit, 'kg');
    expect(controller.weightInGrams, 1250);

    controller.addWeight(250);
    expect(controller.weightText, '1.5');
    expect(controller.weightUnit, 'kg');
    expect(controller.weightInGrams, 1500);

    controller.addWeight(1000);
    expect(controller.weightText, '2.5');
    expect(controller.weightUnit, 'kg');
    expect(controller.weightInGrams, 2500);

    controller.addWeight(2000);
    expect(controller.weightText, '4.5');
    expect(controller.weightUnit, 'kg');
    expect(controller.weightInGrams, 4500);

    controller.dispose();
  });

  test('calculate sends exact active weight in grams to API', () async {
    final client = _RecordingClient();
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
              id: 10,
              name: 'Jakarta Selatan',
              hierarchyLabel: 'Jakarta Selatan, DKI Jakarta',
            ),
          )
          ..setDestination(
            const LocationReference(
              id: 20,
              name: 'Bandung',
              hierarchyLabel: 'Bandung, Jawa Barat',
            ),
          );

    controller.addWeight(250);
    controller.addWeight(250);
    controller.addWeight(1000);
    controller.addWeight(2000);
    controller.setCourier(AppConfig.courierOptions[1]);
    await controller.calculate();

    expect(controller.status, CalculationStatus.success);
    expect(client.lastWeight, '4500');
    expect(controller.weightInGrams, 4500);

    controller.dispose();
  });
}

class _RecordingClient extends http.BaseClient {
  String? lastWeight;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = await request.finalize().bytesToString();
    final params = Uri.splitQueryString(body);
    lastWeight = params['weight'];
    final bytes = utf8.encode(
      jsonEncode({
        'meta': {'message': 'Success', 'code': 200, 'status': 'success'},
        'data': [
          {
            'name': 'JNE',
            'code': 'jne',
            'service': 'REG',
            'description': 'Layanan reguler',
            'cost': 15000,
            'etd': '2-3',
          },
        ],
      }),
    );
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
