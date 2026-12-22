import 'package:flutter/material.dart';

class AssetArtwork extends StatelessWidget {
  final String? assetPath;
  final String? semanticLabel;
  final bool decorative;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final WidgetBuilder fallbackBuilder;

  const AssetArtwork({
    super.key,
    required this.assetPath,
    required this.fallbackBuilder,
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
    final image = Image.asset(
      path,
      fit: fit,
      alignment: alignment,
      semanticLabel: decorative ? null : semanticLabel,
      errorBuilder: (_, _, _) => fallback,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) return child;
        return fallback;
      },
    );
    return _withSemantics(image);
  }

  Widget _withSemantics(Widget child) {
    if (decorative) return ExcludeSemantics(child: child);
    if (semanticLabel == null || semanticLabel!.trim().isEmpty) return child;
    return Semantics(image: true, label: semanticLabel, child: child);
  }
}
