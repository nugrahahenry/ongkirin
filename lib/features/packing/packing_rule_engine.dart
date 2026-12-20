enum PackingItemKind { regular, soft, gift, fragile }

class PackingCandidate {
  final String sku;
  final String name;
  final List<int> innerDimensionsCm;
  final bool isActive;
  final bool isAvailable;

  PackingCandidate({
    required this.sku,
    required this.name,
    required List<int> innerDimensionsCm,
    this.isActive = true,
    this.isAvailable = true,
  }) : innerDimensionsCm = List<int>.unmodifiable(innerDimensionsCm);
}

class PackingInput {
  final List<int> dimensionsCm;
  final int weightGrams;
  final PackingItemKind itemKind;
  final bool extraProtection;

  PackingInput({
    required List<int> dimensionsCm,
    required this.weightGrams,
    required this.itemKind,
    this.extraProtection = false,
  }) : dimensionsCm = List<int>.unmodifiable(dimensionsCm);
}

class PackingRecommendation {
  final PackingCandidate? candidate;
  final List<int> requiredDimensionsCm;
  final String message;
  final bool isFit;

  const PackingRecommendation({
    required this.candidate,
    required this.requiredDimensionsCm,
    required this.message,
    required this.isFit,
  });

  static const sizeOnlyNotice =
      'Rekomendasi berdasarkan ukuran saja. Tidak ada jaminan keamanan atau kapasitas muatan.';
}

class PackingRuleEngine {
  static const maxDimensionCm = 200;
  static const maxWeightGrams = 50000;

  final List<PackingCandidate> candidates;

  PackingRuleEngine(Iterable<PackingCandidate> candidates)
    : candidates = List<PackingCandidate>.unmodifiable(candidates);

  PackingRecommendation recommend(PackingInput input) {
    if (input.dimensionsCm.length != 3 ||
        input.dimensionsCm.any(
          (value) => value <= 0 || value > maxDimensionCm,
        )) {
      return const PackingRecommendation(
        candidate: null,
        requiredDimensionsCm: [],
        message: 'Dimensi harus berisi tiga ukuran positif sampai 200 cm.',
        isFit: false,
      );
    }
    if (input.weightGrams <= 0 || input.weightGrams > maxWeightGrams) {
      return const PackingRecommendation(
        candidate: null,
        requiredDimensionsCm: [],
        message: 'Berat harus lebih besar dari nol dan maksimal 50 kg.',
        isFit: false,
      );
    }

    final buffer = _bufferCm(input.itemKind, input.extraProtection);
    final required = input.dimensionsCm
        .map((value) => value + buffer * 2)
        .toList();
    final fits = candidates
        .where((candidate) => candidate.isActive && candidate.isAvailable)
        .where(
          (candidate) =>
              input.itemKind == PackingItemKind.gift ||
              candidate.sku != 'PKG-023',
        )
        .where((candidate) => _fits(required, candidate.innerDimensionsCm))
        .toList();
    fits.sort((first, second) {
      final firstVolume = _volume(first.innerDimensionsCm);
      final secondVolume = _volume(second.innerDimensionsCm);
      final volumeOrder = firstVolume.compareTo(secondVolume);
      return volumeOrder == 0 ? first.sku.compareTo(second.sku) : volumeOrder;
    });
    final candidate = fits.isEmpty ? null : fits.first;
    return PackingRecommendation(
      candidate: candidate,
      requiredDimensionsCm: List<int>.unmodifiable(required),
      message: candidate == null
          ? 'Tidak ada kemasan aktif yang cocok. Lanjutkan dengan pemeriksaan manual. ${PackingRecommendation.sizeOnlyNotice}'
          : '${candidate.name} (${candidate.sku}) cocok berdasarkan ukuran. ${PackingRecommendation.sizeOnlyNotice}',
      isFit: candidate != null,
    );
  }

  int _bufferCm(PackingItemKind kind, bool extraProtection) {
    final normal = switch (kind) {
      PackingItemKind.gift || PackingItemKind.fragile => 2,
      PackingItemKind.regular || PackingItemKind.soft => 1,
    };
    if (!extraProtection) return normal;
    return switch (kind) {
      PackingItemKind.gift || PackingItemKind.fragile => 3,
      PackingItemKind.regular || PackingItemKind.soft => 2,
    };
  }

  bool _fits(List<int> required, List<int> available) {
    if (available.length != 3) return false;
    final sortedRequired = [...required]..sort();
    final sortedAvailable = [...available]..sort();
    for (var index = 0; index < 3; index++) {
      if (sortedRequired[index] > sortedAvailable[index]) return false;
    }
    return true;
  }

  int _volume(List<int> dimensions) {
    if (dimensions.length != 3) return 1 << 62;
    return dimensions[0] * dimensions[1] * dimensions[2];
  }
}

List<PackingCandidate> e8PackingReferenceCandidates() => [
  PackingCandidate(
    sku: 'PKG-001',
    name: 'Kemasan PKG-001',
    innerDimensionsCm: [25, 20, 15],
  ),
  PackingCandidate(
    sku: 'PKG-002',
    name: 'Kemasan PKG-002',
    innerDimensionsCm: [35, 25, 20],
  ),
  PackingCandidate(
    sku: 'PKG-003',
    name: 'Kemasan PKG-003',
    innerDimensionsCm: [50, 35, 30],
  ),
  PackingCandidate(
    sku: 'PKG-023',
    name: 'Gift box PKG-023',
    innerDimensionsCm: [25, 25, 12],
  ),
];
