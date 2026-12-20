import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:ongkirin/data/models/location_reference.dart';
import 'package:ongkirin/data/services/rajaongkir_service.dart';
import 'package:ongkirin/core/config/app_config.dart';
import 'package:ongkirin/features/calculator/calculator_controller.dart';
import 'package:ongkirin/core/storage/location_history_storage.dart';

void main() {
  test('calculator ignores a stale response after a newer request', () async {
    final client = _SequencedClient();
    final controller =
        CalculatorController(
            service: RajaOngkirService(
              client: client,
              baseUrl: 'https://example.test/api/v1',
            ),
            locationHistoryStorage: _MemoryHistoryStorage(),
          )
          ..apiKey = 'test-key'
          ..setOrigin(
            const LocationReference(
              id: 1,
              name: 'Jakarta',
              hierarchyLabel: 'Jakarta',
            ),
          )
          ..setDestination(
            const LocationReference(
              id: 2,
              name: 'Bandung',
              hierarchyLabel: 'Bandung',
            ),
          )
          ..setCourier(AppConfig.courierOptions[1]);

    controller.setWeightPreset(1000);
    final first = controller.calculate();
    await Future<void>.delayed(Duration.zero);
    controller.setWeightPreset(2000);
    final second = controller.calculate();
    await Future<void>.delayed(Duration.zero);

    client.complete(1, 20000);
    await second;
    expect(controller.options.single.cost, 20000);
    client.complete(0, 10000);
    await first;
    expect(controller.options.single.cost, 20000);

    controller.dispose();
  });
}

class _SequencedClient extends http.BaseClient {
  final requests = <Completer<http.StreamedResponse>>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final completer = Completer<http.StreamedResponse>();
    requests.add(completer);
    return completer.future;
  }

  void complete(int index, int cost) {
    final request = requests[index];
    final response = {
      'meta': {'message': 'Success', 'code': 200, 'status': 'success'},
      'data': [
        {
          'name': 'JNE',
          'code': 'jne',
          'service': 'REG',
          'description': 'Layanan reguler',
          'cost': cost,
          'etd': '2-3 hari',
        },
      ],
    };
    request.complete(
      http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(response))),
        200,
        request: http.Request('POST', Uri.parse('https://example.test')),
        headers: {'content-type': 'application/json'},
      ),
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
