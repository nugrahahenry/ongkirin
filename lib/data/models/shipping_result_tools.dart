import 'shipping_option.dart';

enum ShippingSortMode { all, cheapest, fastest }

class ShippingResultTools {
  const ShippingResultTools._();

  static List<ShippingOption> markCheapest(Iterable<ShippingOption> input) {
    final valid = input
        .where((option) => option.isValid)
        .toList(growable: false);
    if (valid.isEmpty) return const [];
    final cheapest = valid
        .map((option) => option.cost)
        .reduce((first, second) => first < second ? first : second);
    return List<ShippingOption>.unmodifiable(
      valid.map(
        (option) => option.copyWith(isCheapest: option.cost == cheapest),
      ),
    );
  }

  static List<ShippingOption> sort(
    Iterable<ShippingOption> input,
    ShippingSortMode mode,
  ) {
    final items = input.where((option) => option.isValid).toList();
    if (mode == ShippingSortMode.all) {
      return List<ShippingOption>.unmodifiable(items);
    }
    final indexed = [
      for (var index = 0; index < items.length; index++)
        (index: index, option: items[index]),
    ];
    indexed.sort((first, second) {
      final left = first.option;
      final right = second.option;
      if (mode == ShippingSortMode.cheapest) {
        final cost = left.cost.compareTo(right.cost);
        return cost == 0 ? first.index.compareTo(second.index) : cost;
      }
      final leftEta = left.eta;
      final rightEta = right.eta;
      if (leftEta == null && rightEta == null) {
        return first.index.compareTo(second.index);
      }
      if (leftEta == null) return 1;
      if (rightEta == null) return -1;
      final upper = leftEta.upperMinutes.compareTo(rightEta.upperMinutes);
      if (upper != 0) return upper;
      final lower = leftEta.lowerMinutes.compareTo(rightEta.lowerMinutes);
      if (lower != 0) return lower;
      final cost = left.cost.compareTo(right.cost);
      return cost == 0 ? first.index.compareTo(second.index) : cost;
    });
    return List<ShippingOption>.unmodifiable(
      indexed.map((entry) => entry.option),
    );
  }

  static int? cheapestCost(Iterable<ShippingOption> input) {
    final costs = input
        .where((option) => option.isValid)
        .map((option) => option.cost)
        .toList(growable: false);
    if (costs.isEmpty) return null;
    return costs.reduce((first, second) => first < second ? first : second);
  }

  static ShippingEtaRange? fastestEta(Iterable<ShippingOption> input) {
    final known = input
        .where((option) => option.isValid && option.eta != null)
        .map((option) => option.eta!)
        .toList(growable: false);
    if (known.isEmpty) return null;
    known.sort((first, second) {
      final upper = first.upperMinutes.compareTo(second.upperMinutes);
      return upper == 0
          ? first.lowerMinutes.compareTo(second.lowerMinutes)
          : upper;
    });
    return known.first;
  }
}
