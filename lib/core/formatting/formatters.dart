import 'package:intl/intl.dart';

abstract final class OngkirinFormatters {
  static final _idr = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String idr(int? value) {
    if (value == null) return 'Belum tersedia';
    return _idr.format(value);
  }

  static String grams(int? value) {
    if (value == null) return 'Berat belum tersedia';
    return '${NumberFormat.decimalPattern('id_ID').format(value)} g';
  }

  static String bundleQuantity(int quantity, String? unitLabel) {
    final unit = unitLabel?.trim() ?? '';
    if (unit.isEmpty) return '$quantity unit';
    if (unit.startsWith('1 ')) return '$quantity ${unit.substring(2).trim()}';
    if (RegExp(r'^\d').hasMatch(unit)) {
      return quantity == 1 ? unit : '$quantity × $unit';
    }
    return '$quantity $unit';
  }
}
