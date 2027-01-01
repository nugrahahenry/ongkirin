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

  /// Localizes common English provider ETD strings (e.g. `2-3 day`, `1-2 hours`)
  /// into natural Indonesian (`2–3 hari`, `1–2 jam`) while preserving already
  /// localized or custom values.
  static String eta(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return '—';
    return trimmed
        .replaceAllMapped(
          RegExp(r'(\d+)\s*-\s*(\d+)'),
          (m) => '${m.group(1)}–${m.group(2)}',
        )
        .replaceAll(RegExp(r'\bdays?\b', caseSensitive: false), 'hari')
        .replaceAll(RegExp(r'\bhours?\b', caseSensitive: false), 'jam')
        .replaceAll(RegExp(r'\bminutes?\b', caseSensitive: false), 'menit')
        .replaceAll(RegExp(r'\bmins?\b', caseSensitive: false), 'menit')
        .replaceAll(RegExp(r'\bweeks?\b', caseSensitive: false), 'minggu');
  }
}
