import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/features/orders/claim_jpeg.dart';

void main() {
  const soi = [0xff, 0xd8];
  const table = [0xff, 0xdb, 0, 4, 1, 2];
  const scan = [0xff, 0xda, 0, 3, 1, 0xff, 0, 0xe2, 0xff, 0xd9];

  test('Strips APP and comment segments but retains encoded scan bytes', () {
    final jpeg = Uint8List.fromList([
      ...soi,
      0xff,
      0xe0,
      0,
      3,
      0,
      0xff,
      0xe1,
      0,
      3,
      1,
      ...table,
      0xff,
      0xe2,
      0,
      4,
      2,
      3,
      0xff,
      0xfe,
      0,
      3,
      4,
      ...scan,
    ]);
    final clean = stripClaimMetadata(jpeg);
    expect(clean, [...soi, ...table, ...scan]);
    expect(stripClaimMetadata(clean), same(clean));
  });

  test('Rejects broken canvas exports and invalid segment lengths', () {
    for (final bytes in [
      <int>[],
      [...soi, 0xff, 0xe2, 0, 1, ...scan],
      [...soi, 0xff, 0xe2, 0xff, 0xff, ...scan],
      [...soi, ...table, 0xff, 0xd9],
      [...soi, ...table, ...scan, 0],
    ]) {
      expect(
        () => stripClaimMetadata(Uint8List.fromList(bytes)),
        throwsFormatException,
      );
    }
  });
}
