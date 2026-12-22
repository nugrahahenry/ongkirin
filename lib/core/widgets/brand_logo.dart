import 'package:flutter/material.dart';

enum BrandLogoVariant {
  horizontal,
  stacked,
  mark,
  wordmark,
  reversedFull,
  reversedWhite,
  reversedMark,
}

/// Renders only the approved Brand Identity Kit exports.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    required this.variant,
    required this.width,
    this.decorative = false,
  });

  final BrandLogoVariant variant;
  final double width;
  final bool decorative;

  static const _paths = <BrandLogoVariant, String>{
    BrandLogoVariant.horizontal:
        'assets/brand/logo/brand-logo-primary-horizontal.png',
    BrandLogoVariant.stacked: 'assets/brand/logo/brand-logo-stacked.png',
    BrandLogoVariant.mark: 'assets/brand/logo/brand-mark.png',
    BrandLogoVariant.wordmark: 'assets/brand/logo/brand-wordmark.png',
    BrandLogoVariant.reversedFull:
        'assets/brand/variants/brand-logo-primary-horizontal-reversed-full-color.png',
    BrandLogoVariant.reversedWhite:
        'assets/brand/variants/brand-logo-primary-horizontal-reversed-white.png',
    BrandLogoVariant.reversedMark:
        'assets/brand/variants/brand-mark-reversed-white.png',
  };

  static const _ratios = <BrandLogoVariant, double>{
    BrandLogoVariant.horizontal: 2048 / 441,
    BrandLogoVariant.stacked: 2048 / 1532,
    BrandLogoVariant.mark: 1024 / 648,
    BrandLogoVariant.wordmark: 2048 / 598,
    BrandLogoVariant.reversedFull: 2048 / 441,
    BrandLogoVariant.reversedWhite: 2048 / 441,
    BrandLogoVariant.reversedMark: 1024 / 648,
  };

  @override
  Widget build(BuildContext context) {
    final reversed =
        variant == BrandLogoVariant.reversedFull ||
        variant == BrandLogoVariant.reversedWhite ||
        variant == BrandLogoVariant.reversedMark;
    final image = SizedBox(
      width: width,
      height: width / _ratios[variant]!,
      child: Image.asset(
        _paths[variant]!,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stackTrace) => Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Ongkirin',
              style: TextStyle(
                color: reversed ? Colors.white : const Color(0xFF0F172A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
    return decorative
        ? ExcludeSemantics(child: image)
        : Semantics(
            image: true,
            label: 'Ongkirin',
            child: ExcludeSemantics(child: image),
          );
  }
}
