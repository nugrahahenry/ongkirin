class ShippingEtaRange {
  final int lowerMinutes;
  final int upperMinutes;

  const ShippingEtaRange({
    required this.lowerMinutes,
    required this.upperMinutes,
  });

  bool get isKnown => lowerMinutes >= 0 && upperMinutes >= lowerMinutes;

  static ShippingEtaRange? parse(String raw) {
    final value = raw.trim().toLowerCase();
    if (value.isEmpty || value == '-' || value == 'n/a') return null;
    final match = RegExp(
      r'^([0-9]+(?:[.,][0-9]+)?)(?:\s*[-–]\s*([0-9]+(?:[.,][0-9]+)?))?\s*(menit|minute|minutes|jam|hour|hours|hari|day|days)$',
    ).firstMatch(value);
    if (match == null) return null;

    final unit = match.group(3)!;
    final multiplier = switch (unit) {
      'menit' || 'minute' || 'minutes' => 1,
      'jam' || 'hour' || 'hours' => 60,
      'hari' || 'day' || 'days' => 24 * 60,
      _ => 0,
    };
    final lower = _decimalToMinutes(match.group(1)!, multiplier);
    final upper = _decimalToMinutes(
      match.group(2) ?? match.group(1)!,
      multiplier,
    );
    if (lower == null || upper == null || upper < lower) return null;
    return ShippingEtaRange(lowerMinutes: lower, upperMinutes: upper);
  }

  static int? _decimalToMinutes(String raw, int multiplier) {
    final normalized = raw.replaceAll(',', '.');
    final separator = normalized.indexOf('.');
    final wholeText = separator < 0
        ? normalized
        : normalized.substring(0, separator);
    final fractionText = separator < 0
        ? ''
        : normalized.substring(separator + 1);
    final whole = int.tryParse(wholeText);
    if (whole == null) return null;
    final scale = _pow10(fractionText.length);
    final fraction = fractionText.isEmpty ? 0 : int.tryParse(fractionText);
    if (fraction == null) return null;
    final numerator = whole * scale + fraction;
    final total = numerator * multiplier;
    if (total % scale != 0) return null;
    return total ~/ scale;
  }

  static int _pow10(int exponent) {
    var result = 1;
    for (var index = 0; index < exponent; index++) {
      result *= 10;
    }
    return result;
  }
}

class ShippingOption {
  final String courierName;
  final String courierCode;
  final String service;
  final String description;
  final int cost;
  final String etd;
  final bool isCheapest;
  final bool isValid;

  const ShippingOption({
    required this.courierName,
    required this.courierCode,
    required this.service,
    required this.description,
    required this.cost,
    required this.etd,
    this.isCheapest = false,
    this.isValid = true,
  });

  ShippingEtaRange? get eta => ShippingEtaRange.parse(etd);

  ShippingOption copyWith({bool? isCheapest}) {
    return ShippingOption(
      courierName: courierName,
      courierCode: courierCode,
      service: service,
      description: description,
      cost: cost,
      etd: etd,
      isCheapest: isCheapest ?? this.isCheapest,
      isValid: isValid,
    );
  }

  factory ShippingOption.fromCurrentJson(Map<String, dynamic> json) {
    final parsedCost = _parsePositiveCost(json['cost']);
    final courierName = '${json['name'] ?? ''}'.trim();
    final courierCode = '${json['code'] ?? ''}'.trim().toLowerCase();
    final service = '${json['service'] ?? ''}'.trim();
    return ShippingOption(
      courierName: courierName,
      courierCode: courierCode,
      service: service.isEmpty ? 'Layanan' : service,
      description: '${json['description'] ?? ''}'.trim(),
      cost: parsedCost ?? 0,
      etd: '${json['etd'] ?? '-'}'.trim(),
      isValid:
          parsedCost != null &&
          courierName.isNotEmpty &&
          courierCode.isNotEmpty,
    );
  }

  factory ShippingOption.fromLegacyJson(
    Map<String, dynamic> courier,
    Map<String, dynamic> service,
  ) {
    final costList = service['cost'] as List<dynamic>? ?? const [];
    final firstCost = costList.isNotEmpty && costList.first is Map
        ? Map<String, dynamic>.from(costList.first as Map)
        : <String, dynamic>{};
    final parsedCost = _parsePositiveCost(firstCost['value']);
    final courierName = '${courier['name'] ?? ''}'.trim();
    final courierCode = '${courier['code'] ?? ''}'.trim().toLowerCase();
    final serviceName = '${service['service'] ?? ''}'.trim();
    return ShippingOption(
      courierName: courierName,
      courierCode: courierCode,
      service: serviceName.isEmpty ? 'Layanan' : serviceName,
      description: '${service['description'] ?? ''}'.trim(),
      cost: parsedCost ?? 0,
      etd: '${firstCost['etd'] ?? '-'}'.trim(),
      isValid:
          parsedCost != null &&
          courierName.isNotEmpty &&
          courierCode.isNotEmpty,
    );
  }

  static int? _parsePositiveCost(Object? raw) {
    if (raw is int && raw > 0) return raw;
    if (raw is String && RegExp(r'^[0-9]+$').hasMatch(raw.trim())) {
      final parsed = int.tryParse(raw.trim());
      return parsed != null && parsed > 0 ? parsed : null;
    }
    return null;
  }
}
