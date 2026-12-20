/// Exact decimal parsing for the calculator's canonical gram value.
///
/// The parser deliberately avoids floating point arithmetic. This keeps a
/// draft such as `1.234 kg` exact while rejecting values that cannot be
/// represented as whole grams.
class WeightParseResult {
  final int? grams;
  final String? errorMessage;

  const WeightParseResult._({this.grams, this.errorMessage});

  const WeightParseResult.valid(int grams) : this._(grams: grams);

  const WeightParseResult.invalid(String message)
    : this._(errorMessage: message);

  bool get isValid => grams != null;
}

class WeightParser {
  static final RegExp _decimalPattern = RegExp(r'^[0-9]+([.,][0-9]+)?$');

  const WeightParser._();

  static WeightParseResult parse(String raw, String unit) {
    final value = raw.trim();
    if (value.isEmpty) {
      return const WeightParseResult.invalid('Berat belum diisi.');
    }
    if (!_decimalPattern.hasMatch(value)) {
      return const WeightParseResult.invalid(
        'Gunakan angka desimal tanpa tanda, pengelompokan, atau eksponen.',
      );
    }

    final normalized = value.replaceAll(',', '.');
    final separator = normalized.indexOf('.');
    final wholeText = separator == -1
        ? normalized
        : normalized.substring(0, separator);
    final fractionText = separator == -1
        ? ''
        : normalized.substring(separator + 1);
    final whole = int.tryParse(wholeText);
    if (whole == null) {
      return const WeightParseResult.invalid('Berat tidak valid.');
    }

    int grams;
    if (unit == 'kg') {
      if (fractionText.length > 3) {
        return const WeightParseResult.invalid(
          'Berat kilogram harus tepat sampai tiga angka desimal.',
        );
      }
      final paddedFraction = fractionText.padRight(3, '0');
      final fraction = paddedFraction.isEmpty
          ? 0
          : int.tryParse(paddedFraction);
      if (fraction == null) {
        return const WeightParseResult.invalid('Berat tidak valid.');
      }
      grams = whole * 1000 + fraction;
    } else if (unit == 'gram') {
      if (fractionText.isNotEmpty) {
        return const WeightParseResult.invalid(
          'Berat gram harus berupa bilangan bulat.',
        );
      }
      grams = whole;
    } else {
      return const WeightParseResult.invalid('Satuan berat tidak dikenali.');
    }

    if (grams <= 0) {
      return const WeightParseResult.invalid(
        'Masukkan berat paket yang lebih besar dari nol.',
      );
    }
    return WeightParseResult.valid(grams);
  }

  static String formatGrams(int grams, {String? unit}) {
    if (grams <= 0) return '0';
    if (unit == 'gram' || (unit == null && grams < 1000)) {
      return '$grams';
    }
    final whole = grams ~/ 1000;
    final fraction = grams % 1000;
    if (fraction == 0) return '$whole';
    final fractionText = fraction
        .toString()
        .padLeft(3, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '$whole.$fractionText';
  }
}
