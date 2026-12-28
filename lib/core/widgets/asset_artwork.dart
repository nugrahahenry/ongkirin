import 'package:flutter/material.dart';

/// Shared image loader separating four distinct presentation states:
/// 1. Missing/empty path -> [fallbackBuilder].
/// 2. Decoding / first frame not ready (`frame == null`) -> [loadingBuilder]
///    (defaults to a quiet neutral placeholder, never the error fallback).
/// 3. Decoded frame ready -> rendered [Image.asset].
/// 4. Actual decode/load failure (`errorBuilder`) -> [fallbackBuilder].
class AssetArtwork extends StatelessWidget {
  final String? assetPath;
  final String? semanticLabel;
  final bool decorative;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final WidgetBuilder fallbackBuilder;
  final WidgetBuilder? loadingBuilder;

  const AssetArtwork({
    super.key,
    required this.assetPath,
    required this.fallbackBuilder,
    this.loadingBuilder,
    this.semanticLabel,
    this.decorative = false,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = _withSemantics(fallbackBuilder(context));
    final path = assetPath;
    if (path == null || path.trim().isEmpty) return fallback;
    final loadingPlaceholder = ExcludeSemantics(
      child: loadingBuilder != null
          ? loadingBuilder!(context)
          : const _NeutralArtworkLoadingPlaceholder(),
    );
    final image = Image.asset(
      path,
      fit: fit,
      alignment: alignment,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) return child;
        return loadingPlaceholder;
      },
    );
    return _withSemantics(image);
  }

  Widget _withSemantics(Widget child) {
    if (decorative) return ExcludeSemantics(child: child);
    final label = semanticLabel?.trim() ?? '';
    if (label.isEmpty) return child;
    return Semantics(
      image: true,
      label: label,
      excludeSemantics: true,
      child: child,
    );
  }
}

class _NeutralArtworkLoadingPlaceholder extends StatelessWidget {
  const _NeutralArtworkLoadingPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      key: ValueKey('asset-artwork-loading'),
      decoration: BoxDecoration(
        color: Color(0xFFEDF4F1),
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      child: SizedBox.expand(),
    );
  }
}
