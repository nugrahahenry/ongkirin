import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/validation/weight_parser.dart';
import 'package:ongkirin/data/models/shipping_option.dart';
import 'package:ongkirin/data/models/shipping_result_tools.dart';
import 'package:ongkirin/features/packing/packing_rule_engine.dart';
import 'package:ongkirin/features/stores/store_recommendation_engine.dart';
import 'package:ongkirin/features/tracking/tracking_adapter.dart';

void main() {
  group('E8 weight contract', () {
    test('parses exact kg decimals without rounding', () {
      expect(WeightParser.parse('1.234', 'kg').grams, 1234);
      expect(WeightParser.parse('0,001', 'kg').grams, 1);
      expect(WeightParser.parse('2.5', 'gram').isValid, isFalse);
      expect(WeightParser.parse('1.0001', 'kg').isValid, isFalse);
      expect(WeightParser.parse('1e2', 'kg').isValid, isFalse);
      expect(WeightParser.parse('1,000', 'kg').grams, 1000);
    });

    test('formats canonical grams for the selected unit', () {
      expect(WeightParser.formatGrams(1500, unit: 'kg'), '1.5');
      expect(WeightParser.formatGrams(1500, unit: 'gram'), '1500');
    });
  });

  group('E8 shipping result contract', () {
    final options = [
      const ShippingOption(
        courierName: 'Unknown',
        courierCode: 'unknown',
        service: 'X',
        description: '',
        cost: 10000,
        etd: '-',
      ),
      const ShippingOption(
        courierName: 'Fast',
        courierCode: 'fast',
        service: 'X',
        description: '',
        cost: 15000,
        etd: '2-3 jam',
      ),
      const ShippingOption(
        courierName: 'Cheap',
        courierCode: 'cheap',
        service: 'X',
        description: '',
        cost: 9000,
        etd: '1-2 hari',
      ),
    ];

    test('ETA parsing is anchored and preserves unknown values', () {
      expect(ShippingEtaRange.parse('2-3 jam')?.upperMinutes, 180);
      expect(ShippingEtaRange.parse('2-3'), isNull);
      expect(ShippingEtaRange.parse('besok'), isNull);
    });

    test('all preserves input and modes sort every alternative', () {
      expect(
        ShippingResultTools.sort(
          options,
          ShippingSortMode.all,
        ).map((option) => option.courierCode),
        ['unknown', 'fast', 'cheap'],
      );
      expect(
        ShippingResultTools.sort(
          options,
          ShippingSortMode.cheapest,
        ).map((option) => option.courierCode),
        ['cheap', 'unknown', 'fast'],
      );
      expect(
        ShippingResultTools.sort(
          options,
          ShippingSortMode.fastest,
        ).map((option) => option.courierCode),
        ['fast', 'cheap', 'unknown'],
      );
    });

    test('malformed cost is invalid and cannot become a zero option', () {
      final invalid = ShippingOption.fromCurrentJson({
        'name': 'JNE',
        'code': 'jne',
        'service': 'REG',
        'cost': 'Rp 10.000',
      });
      expect(invalid.isValid, isFalse);
      expect(ShippingResultTools.markCheapest([invalid]), isEmpty);
    });
  });

  test('packing engine applies protection buffers and gift restriction', () {
    final engine = PackingRuleEngine(e8PackingReferenceCandidates());
    final regular = engine.recommend(
      PackingInput(
        dimensionsCm: [20, 15, 10],
        weightGrams: 1000,
        itemKind: PackingItemKind.regular,
      ),
    );
    expect(regular.candidate?.sku, 'PKG-001');
    expect(regular.message, contains('ukuran saja'));

    final gift = engine.recommend(
      PackingInput(
        dimensionsCm: [20, 20, 8],
        weightGrams: 1000,
        itemKind: PackingItemKind.regular,
      ),
    );
    expect(gift.candidate?.sku, isNot('PKG-023'));
  });

  test(
    'store recommendations require verified stores and recipient coordinates',
    () {
      const stores = [
        StoreCandidate(
          id: 'verified',
          name: 'Verified',
          latitude: -6.2,
          longitude: 106.8,
          isVerified: true,
        ),
        StoreCandidate(
          id: 'unverified',
          name: 'Unverified',
          latitude: -6.21,
          longitude: 106.81,
        ),
      ];
      const engine = StoreRecommendationEngine();
      expect(
        engine.recommend(
          stores: stores,
          recipientLatitude: null,
          recipientLongitude: null,
        ),
        isEmpty,
      );
      final results = engine.recommend(
        stores: stores,
        recipientLatitude: -6.2,
        recipientLongitude: 106.8,
      );
      expect(results, hasLength(1));
      expect(results.single.distanceLabel, contains('garis lurus'));
    },
  );

  test(
    'tracking adapter validates identifiers and stays unavailable',
    () async {
      expect(
        const TrackingRequest(courierCode: 'jne', awb: '0012345678').isValid,
        isTrue,
      );
      expect(
        const TrackingRequest(courierCode: 'jne', awb: 'bad awb').isValid,
        isFalse,
      );
      expect(
        () => const UnavailableTrackingAdapter().lookup(
          const TrackingRequest(courierCode: 'jne', awb: '0012345678'),
        ),
        throwsStateError,
      );
    },
  );
}
