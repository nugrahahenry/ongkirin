import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/ui_palette.dart';

/// Original layered, route-animated launcher for **Cek Ongkir**.
///
/// Uses lightweight 2D CustomPainter route arcs, specular highlights, and
/// tactile hover/press/focus physics (never claims to be a 3D rigged asset).
/// Respects `MediaQuery.disableAnimations` for reduced-motion accessibility.
class CekOngkirCenterpiece extends StatefulWidget {
  const CekOngkirCenterpiece.docked({
    super.key,
    required this.onTap,
    this.size = 62,
  }) : _variant = _CenterpieceVariant.docked;

  const CekOngkirCenterpiece.sidebarExpanded({super.key, required this.onTap})
    : _variant = _CenterpieceVariant.sidebarExpanded,
      size = 54;

  const CekOngkirCenterpiece.sidebarCompact({
    super.key,
    required this.onTap,
    this.size = 52,
  }) : _variant = _CenterpieceVariant.sidebarCompact;

  final VoidCallback onTap;
  final double size;
  final _CenterpieceVariant _variant;

  @override
  State<CekOngkirCenterpiece> createState() => _CekOngkirCenterpieceState();
}

enum _CenterpieceVariant { docked, sidebarExpanded, sidebarCompact }

class _CekOngkirCenterpieceState extends State<CekOngkirCenterpiece>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  bool _animating = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.disableAnimationsOf(context);
    if (disable && _animating) {
      _pulseController.stop();
      _pulseController.value = 0.25;
      _animating = false;
    } else if (!disable && !_animating) {
      _pulseController.repeat();
      _animating = true;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  double get _scale {
    if (_pressed) return 0.95;
    if (_hovered) return 1.05;
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: 'Cek Ongkir. Buka kalkulator pengiriman.',
      child: FocusableActionDetector(
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        mouseCursor: SystemMouseCursors.click,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: reduced ? 1.0 : _scale,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutBack,
            child: switch (widget._variant) {
              _CenterpieceVariant.docked => _buildDockedCircle(reduced),
              _CenterpieceVariant.sidebarCompact => _buildCompactRailCircle(
                reduced,
              ),
              _CenterpieceVariant.sidebarExpanded => _buildExpandedCard(
                reduced,
              ),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDockedCircle(bool reduced) {
    final sz = widget.size;
    return Tooltip(
      message: 'Cek ongkir',
      child: SizedBox(
        width: sz + 12,
        height: sz + 12,
        child: AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final t = reduced ? 0.25 : _pulseController.value;
            final glowAlpha = _hovered
                ? 112
                : (68 + (math.sin(t * math.pi * 2) * 18)).round();
            return Stack(
              alignment: Alignment.center,
              children: [
                // Outer animated shipping-route halo ring.
                CustomPaint(
                  size: Size(sz + 10, sz + 10),
                  painter: _RouteOrbitPainter(
                    progress: t,
                    highlighted: _hovered || _focused,
                    ringColor: const Color(0xFF14B8A6),
                    pinColor: UiPalette.accent,
                  ),
                ),
                // Main tactile 3D-inspired button sphere.
                Container(
                  width: sz,
                  height: sz,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppGradients.premiumTeal,
                    border: Border.all(
                      color: _focused ? UiPalette.accent : Colors.white,
                      width: _focused ? 3.2 : 3.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.teal700.withAlpha(glowAlpha),
                        blurRadius: _hovered ? 18 : 13,
                        offset: const Offset(0, 6),
                      ),
                      const BoxShadow(
                        color: Color(0x330F172A),
                        blurRadius: 6,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Subtle top specular glass sheen.
                        Positioned(
                          top: -sz * 0.28,
                          left: sz * 0.08,
                          right: sz * 0.08,
                          child: Container(
                            height: sz * 0.62,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withAlpha(78),
                                  Colors.white.withAlpha(0),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                        child!,
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.calculate_rounded, size: 22, color: Colors.white),
              SizedBox(height: 1),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 5),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Cek Ongkir',
                    maxLines: 1,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactRailCircle(bool reduced) {
    final sz = widget.size;
    return Tooltip(
      message: 'Cek Ongkir — Hitung tarif cepat',
      child: SizedBox(
        width: sz + 8,
        height: sz + 8,
        child: AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final t = reduced ? 0.25 : _pulseController.value;
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size(sz + 8, sz + 8),
                  painter: _RouteOrbitPainter(
                    progress: t,
                    highlighted: _hovered || _focused,
                    ringColor: const Color(0xFF0D9488),
                    pinColor: UiPalette.accent,
                  ),
                ),
                Container(
                  width: sz,
                  height: sz,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppGradients.premiumTeal,
                    border: Border.all(
                      color: _focused
                          ? UiPalette.accent
                          : Colors.white.withAlpha(220),
                      width: _focused ? 2.6 : 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.teal700.withAlpha(_hovered ? 96 : 64),
                        blurRadius: _hovered ? 16 : 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          top: -sz * 0.28,
                          left: sz * 0.1,
                          right: sz * 0.1,
                          child: Container(
                            height: sz * 0.56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withAlpha(72),
                                  Colors.white.withAlpha(0),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                        child!,
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
          child: const Icon(
            Icons.calculate_rounded,
            color: Colors.white,
            size: 22,
          ),
        ),
      ),
    );
  }

  Widget _buildExpandedCard(bool reduced) {
    return Tooltip(
      message: 'Buka kalkulator ongkos kirim',
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          final t = reduced ? 0.25 : _pulseController.value;
          return Container(
            decoration: BoxDecoration(
              gradient: AppGradients.premiumTeal,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _focused
                    ? UiPalette.accent
                    : Colors.white.withAlpha(_hovered ? 90 : 40),
                width: _focused ? 2.2 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.teal700.withAlpha(_hovered ? 96 : 68),
                  blurRadius: _hovered ? 18 : 12,
                  offset: const Offset(0, 5),
                ),
                const BoxShadow(
                  color: Color(0x220F172A),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  // Subtle animated diagonal route ribbon + pin trail.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _SidebarRouteRibbonPainter(
                          progress: t,
                          highlighted: _hovered,
                        ),
                      ),
                    ),
                  ),
                  // Top glass sheen.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 24,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withAlpha(42),
                              Colors.white.withAlpha(0),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        // Tactile icon disc with amber route dot.
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(42),
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: Colors.white.withAlpha(80),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.calculate_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: UiPalette.accent,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF0D7D74),
                                      width: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Cek Ongkir',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  letterSpacing: -0.1,
                                  height: 1.15,
                                ),
                              ),
                              Text(
                                'Hitung tarif cepat',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Color(0xFFD6F4EE),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                        AnimatedSlide(
                          offset: _hovered
                              ? const Offset(0.18, 0)
                              : Offset.zero,
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RouteOrbitPainter extends CustomPainter {
  const _RouteOrbitPainter({
    required this.progress,
    required this.highlighted,
    required this.ringColor,
    required this.pinColor,
  });

  final double progress;
  final bool highlighted;
  final Color ringColor;
  final Color pinColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 1.5;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = highlighted ? 2.0 : 1.4
      ..color = ringColor.withAlpha(highlighted ? 110 : 58);
    canvas.drawCircle(center, radius, trackPaint);

    // Gliding luminous arc suggesting active route scan.
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = highlighted ? 2.4 : 1.8
      ..strokeCap = StrokeCap.round
      ..color = ringColor.withAlpha(highlighted ? 235 : 175);
    final startAngle = progress * math.pi * 2 - math.pi / 2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      math.pi * 0.42,
      false,
      arcPaint,
    );

    // Tiny amber destination pin orbiting at the tip of the arc.
    final tipAngle = startAngle + math.pi * 0.42;
    final tip = Offset(
      center.dx + math.cos(tipAngle) * radius,
      center.dy + math.sin(tipAngle) * radius,
    );
    canvas.drawCircle(tip, highlighted ? 3.2 : 2.6, Paint()..color = pinColor);
    canvas.drawCircle(
      tip,
      highlighted ? 5.2 : 4.2,
      Paint()..color = pinColor.withAlpha(72),
    );
  }

  @override
  bool shouldRepaint(covariant _RouteOrbitPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.highlighted != highlighted;
  }
}

class _SidebarRouteRibbonPainter extends CustomPainter {
  const _SidebarRouteRibbonPainter({
    required this.progress,
    required this.highlighted,
  });

  final double progress;
  final bool highlighted;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(-10, size.height * 0.88)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.62,
        size.width * 0.58,
        size.height * 0.18,
        size.width + 10,
        size.height * 0.26,
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withAlpha(highlighted ? 52 : 28),
    );

    // Subtle moving glint pulse along horizontal band.
    final glintX = (progress * 1.4 - 0.2) * size.width;
    final glintRect = Rect.fromLTWH(glintX - 28, 0, 56, size.height);
    canvas.drawRect(
      glintRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withAlpha(0),
            Colors.white.withAlpha(highlighted ? 36 : 22),
            Colors.white.withAlpha(0),
          ],
        ).createShader(glintRect),
    );
  }

  @override
  bool shouldRepaint(covariant _SidebarRouteRibbonPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.highlighted != highlighted;
  }
}
