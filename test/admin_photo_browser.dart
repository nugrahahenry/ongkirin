// Browser only. Run with node tool/refund-chrome.mjs --product-photos.
// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/features/orders/claim_jpeg.dart';
import 'package:ongkirin/features/orders/claim_photo_web.dart';

void main() {
  for (final type in ['image/jpeg', 'image/png', 'image/webp']) {
    test(
      'Chrome converts $type to a bounded, decodable product photo',
      () async {
        final canvas = html.CanvasElement(width: 1620, height: 900);
        canvas.context2D
          ..fillStyle = '#005b53'
          ..fillRect(0, 0, 820, 810);
        final raw = canvas.toDataUrl(type);
        expect(raw, startsWith('data:$type;base64,'));
        final file = html.File(
          [base64Decode(raw.split(',').last)],
          'product',
          {'type': type},
        );
        if (type == 'image/webp') {
          await expectLater(encodeClaimPhoto(file), throwsFormatException);
        }
        final photo = await encodeClaimPhoto(file, allowWebp: true);
        expect(photo.length, lessThanOrEqualTo(384 * 1024));
        expect(stripClaimMetadata(photo), same(photo));
        final img = html.ImageElement();
        final load = img.onLoad.first;
        img.src = 'data:image/jpeg;base64,${base64Encode(photo)}';
        await load.timeout(const Duration(seconds: 4));
        expect(img.naturalWidth, 1080);
        expect(img.naturalHeight, 600);
      },
    );
  }

  test(
    'Chrome rejects oversized, corrupt or unsupported product files',
    () async {
      for (final file in [
        html.File(
          [Uint8List(4 * 1024 * 1024 + 1)],
          'large',
          {'type': 'image/png'},
        ),
        html.File(['invalid'], 'bad', {'type': 'image/jpeg'}),
        html.File(['<svg/>'], 'other', {'type': 'image/svg+xml'}),
      ]) {
        await expectLater(
          encodeClaimPhoto(file, allowWebp: true),
          throwsFormatException,
        );
      }
    },
  );
}
