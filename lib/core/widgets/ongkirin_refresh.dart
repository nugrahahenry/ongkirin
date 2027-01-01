import 'dart:async';

import 'package:flutter/material.dart';

/// Rotates a refresh/sync icon smoothly while [spinning] is true.
/// Respects `MediaQuery.disableAnimationsOf(context)`.
class SpinningRefreshIcon extends StatefulWidget {
  const SpinningRefreshIcon({
    super.key,
    this.icon = Icons.refresh_rounded,
    this.size,
    this.color,
    this.spinning = false,
  });

  final IconData icon;
  final double? size;
  final Color? color;
  final bool spinning;

  @override
  State<SpinningRefreshIcon> createState() => _SpinningRefreshIconState();
}

class _SpinningRefreshIconState extends State<SpinningRefreshIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant SpinningRefreshIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spinning != widget.spinning) _sync();
  }

  void _sync() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.spinning && !reduced) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: Icon(widget.icon, size: widget.size, color: widget.color),
    );
  }
}

/// Mixin helper providing a finite visual spin pulse on button taps so fast
/// callbacks still give clear loading feedback without breaking `pumpAndSettle`.
mixin RefreshSpinPulse<T extends StatefulWidget> on State<T> {
  bool _pulse = false;
  Timer? _timer;

  bool get isSpinPulseActive => _pulse;

  void triggerRefreshPulse({
    Duration duration = const Duration(milliseconds: 620),
  }) {
    _timer?.cancel();
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _pulse = true);
    _timer = Timer(duration, () {
      if (mounted) setState(() => _pulse = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// IconButton whose refresh icon rotates smoothly on tap or while [spinning].
class AnimatedRefreshIconButton extends StatefulWidget {
  const AnimatedRefreshIconButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Muat ulang',
    this.icon = Icons.refresh_rounded,
    this.size,
    this.color,
    this.spinning = false,
    this.filledTonal = false,
  });

  final VoidCallback? onPressed;
  final String tooltip;
  final IconData icon;
  final double? size;
  final Color? color;
  final bool spinning;
  final bool filledTonal;

  @override
  State<AnimatedRefreshIconButton> createState() =>
      _AnimatedRefreshIconButtonState();
}

class _AnimatedRefreshIconButtonState extends State<AnimatedRefreshIconButton>
    with RefreshSpinPulse<AnimatedRefreshIconButton> {
  void _handleTap() {
    final cb = widget.onPressed;
    if (cb == null) return;
    triggerRefreshPulse();
    cb();
  }

  @override
  Widget build(BuildContext context) {
    final glyph = SpinningRefreshIcon(
      icon: widget.icon,
      size: widget.size,
      color: widget.color,
      spinning: widget.spinning || isSpinPulseActive,
    );
    if (widget.filledTonal) {
      return IconButton.filledTonal(
        tooltip: widget.tooltip,
        onPressed: widget.onPressed == null ? null : _handleTap,
        icon: glyph,
      );
    }
    return IconButton(
      tooltip: widget.tooltip,
      onPressed: widget.onPressed == null ? null : _handleTap,
      icon: glyph,
    );
  }
}

/// OutlinedButton or TextButton with a spinning refresh icon on press/loading.
class AnimatedRefreshButton extends StatefulWidget {
  const AnimatedRefreshButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon = Icons.refresh_rounded,
    this.iconSize = 18,
    this.spinning = false,
    this.outlined = true,
    this.style,
  });

  final VoidCallback? onPressed;
  final String label;
  final IconData icon;
  final double iconSize;
  final bool spinning;
  final bool outlined;
  final ButtonStyle? style;

  @override
  State<AnimatedRefreshButton> createState() => _AnimatedRefreshButtonState();
}

class _AnimatedRefreshButtonState extends State<AnimatedRefreshButton>
    with RefreshSpinPulse<AnimatedRefreshButton> {
  void _handleTap() {
    final cb = widget.onPressed;
    if (cb == null) return;
    triggerRefreshPulse();
    cb();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.spinning || isSpinPulseActive;
    final glyph = SpinningRefreshIcon(
      icon: widget.icon,
      size: widget.iconSize,
      spinning: active,
    );
    final labelText = Text(widget.label);
    if (widget.outlined) {
      return OutlinedButton.icon(
        style: widget.style,
        onPressed: widget.onPressed == null ? null : _handleTap,
        icon: glyph,
        label: labelText,
      );
    }
    return TextButton.icon(
      style: widget.style,
      onPressed: widget.onPressed == null ? null : _handleTap,
      icon: glyph,
      label: labelText,
    );
  }
}
