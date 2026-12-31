import 'dart:typed_data';

/// Strip application and comment segments added by browser encoders (including
/// ICC profiles). Only process a fresh canvas export, never the original file.
/// The compressed scan is opaque and must stay byte-for-byte intact.
Uint8List stripClaimMetadata(Uint8List jpeg) {
  final data = ByteData.sublistView(jpeg);
  if (jpeg.length < 8 ||
      data.getUint16(0) != 0xffd8 ||
      data.getUint16(jpeg.length - 2) != 0xffd9) {
    throw const FormatException();
  }
  final output = BytesBuilder(copy: false);
  int start = 0;
  int offset = 2;
  while (offset + 4 <= jpeg.length - 2) {
    final marker = data.getUint16(offset);
    final size = data.getUint16(offset + 2);
    final end = offset + 2 + size;
    if (jpeg[offset] != 0xff || size < 2 || end >= jpeg.length - 2) {
      throw const FormatException();
    }
    if (marker == 0xffda) {
      if (start == 0) return jpeg;
      output.add(Uint8List.sublistView(jpeg, start));
      return output.takeBytes();
    }
    if ((marker >= 0xffe0 && marker <= 0xffef) || marker == 0xfffe) {
      output.add(Uint8List.sublistView(jpeg, start, offset));
      start = end;
    }
    offset = end;
  }
  throw const FormatException();
}
