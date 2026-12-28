import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/data/services/rajaongkir_service.dart';
import 'package:ongkirin/features/location_search/location_search_sheet.dart';

class _ScriptedLocationClient extends http.BaseClient {
  _ScriptedLocationClient(this.handler);

  final http.Response Function(http.BaseRequest request) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = handler(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

void main() {
  testWidgets(
    'LocationSearchSheet clears stale empty state when next search fails',
    (tester) async {
      var call = 0;
      final client = _ScriptedLocationClient((_) {
        call++;
        if (call == 1) {
          return http.Response(
            jsonEncode({
              'meta': {'code': 200},
              'data': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'meta': {'message': 'Server error'},
          }),
          500,
          headers: {'content-type': 'application/json'},
        );
      });
      final service = RajaOngkirService(
        client: client,
        baseUrl: 'https://example.test/api/v1',
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: LocationSearchSheet(
              apiKey: 'test-key',
              service: service,
              title: 'Pilih kota',
            ),
          ),
        ),
      );

      // 1st search returns empty list -> shows empty state artwork/text.
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(
        find.text('Lokasi tidak ditemukan. Coba kata kunci lain.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('location-search-empty-artwork')),
        findsOneWidget,
      );

      // 2nd search fails -> stale empty state must be cleared.
      await tester.enterText(find.byType(TextField), 'bandung');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(
        find.text('Lokasi tidak ditemukan. Coba kata kunci lain.'),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('location-search-empty-artwork')),
        findsNothing,
      );
      expect(find.text('Server error'), findsOneWidget);
    },
  );

  testWidgets(
    'LocationSearchSheet clears stale results when next search fails',
    (tester) async {
      var call = 0;
      final client = _ScriptedLocationClient((_) {
        call++;
        if (call == 1) {
          return http.Response(
            jsonEncode({
              'meta': {'code': 200},
              'data': [
                {
                  'id': 1,
                  'label': 'BANDUNG, JAWA BARAT',
                  'province_name': 'JAWA BARAT',
                  'city_name': 'BANDUNG',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'meta': {'message': 'Timeout'},
          }),
          503,
          headers: {'content-type': 'application/json'},
        );
      });
      final service = RajaOngkirService(
        client: client,
        baseUrl: 'https://example.test/api/v1',
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: LocationSearchSheet(
              apiKey: 'test-key',
              service: service,
              title: 'Pilih kota',
            ),
          ),
        ),
      );

      // 1st search returns a location.
      await tester.enterText(find.byType(TextField), 'bandung');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('BANDUNG, JAWA BARAT'), findsAtLeastNWidgets(1));

      // 2nd search fails -> stale result must be cleared.
      await tester.enterText(find.byType(TextField), 'jakarta');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('BANDUNG, JAWA BARAT'), findsNothing);
      expect(find.text('Timeout'), findsOneWidget);
    },
  );
}
