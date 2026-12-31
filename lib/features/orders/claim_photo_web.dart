// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:math' as math;
import 'dart:typed_data';

import 'claim_jpeg.dart';

Future<Uint8List?> pickClaimPhoto() => _pick(allowWebp: false);
Future<Uint8List?> pickProductPhoto() => _pick(allowWebp: true);

Future<Uint8List?> _pick({required bool allowWebp}) async {
  final input = html.FileUploadInputElement()
    ..accept = allowWebp
        ? 'image/jpeg,image/png,image/webp'
        : 'image/jpeg,image/png';
  final chosen = Future.any([input.onChange.first, input.on['cancel'].first]);
  input.click();
  await chosen.timeout(const Duration(minutes: 3));
  final file = input.files?.firstOrNull;
  if (file == null) return null;
  return encodeClaimPhoto(file, allowWebp: allowWebp);
}

/// Decode locally and send canvas pixels only, without original file name or EXIF.
Future<Uint8List> encodeClaimPhoto(
  html.File file, {
  bool allowWebp = false,
}) async {
  if (![
        'image/jpeg',
        'image/png',
        if (allowWebp) 'image/webp',
      ].contains(file.type) ||
      file.size > 4 * 1024 * 1024) {
    throw const FormatException();
  }
  final url = html.Url.createObjectUrl(file);
  try {
    final img = html.ImageElement();
    final loaded = Future.any([img.onLoad.first, img.onError.first]);
    img.src = url;
    await loaded.timeout(const Duration(seconds: 12));
    if (img.naturalWidth < 1 ||
        img.naturalHeight < 1 ||
        img.naturalWidth * img.naturalHeight > 32000000) {
      throw const FormatException();
    }
    for (final size in [1080, 800, 600]) {
      final scale = math.min(
        1.0,
        size / math.max(img.naturalWidth, img.naturalHeight),
      );
      final w = math.max(1, (scale * img.naturalWidth).round());
      final h = math.max(1, (scale * img.naturalHeight).round());
      final canvas = html.CanvasElement(width: w, height: h);
      canvas.context2D
        ..fillStyle = '#ffffff'
        ..fillRect(0, 0, w, h)
        ..drawImageScaled(img, 0, 0, w, h);
      final src = canvas.toDataUrl('image/jpeg', 0.82);
      if (!src.startsWith('data:image/jpeg;base64,')) {
        throw const FormatException();
      }
      final bytes = stripClaimMetadata(base64Decode(src.split(',').last));
      if (bytes.length <= 384 * 1024) return bytes;
    }
    throw const FormatException();
  } finally {
    html.Url.revokeObjectUrl(url);
  }
}
