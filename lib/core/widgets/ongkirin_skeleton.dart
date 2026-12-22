import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Shared Ongkirin skeleton loading components modeled on
/// `ui-skeleton-loading-board-reference-only.png`.
///
/// Animations automatically pause into a static neutral placeholder when
/// reduced motion (`MediaQuery.disableAnimations`) is enabled.
class OngkirinShimmer extends StatefulWidget {
  final Widget child;

  const OngkirinShimmer({super.key, required this.child});

  @override
  State<OngkirinShimmer> createState() => _OngkirinShimmerState();
}

class _OngkirinShimmerState extends State<OngkirinShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    if (disableMotion) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        final beginX = -1.6 + (t * 3.2);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(beginX - 0.6, 0),
            end: Alignment(beginX + 0.6, 0),
            colors: const [
              Color(0x00FFFFFF),
              Color(0x88FFFFFF),
              Color(0x00FFFFFF),
            ],
            stops: const [0.15, 0.5, 0.85],
          ).createShader(bounds),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  final Color color;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
    this.color = const Color(0xFFDCE5EE),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Horizontal category strip placeholder matching the Supply skeleton board.
class OngkirinCategoryStripSkeleton extends StatelessWidget {
  final int count;

  const OngkirinCategoryStripSkeleton({super.key, this.count = 5});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat kategori',
      child: OngkirinShimmer(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Row(
            children: List.generate(
              count,
              (index) => const Padding(
                padding: EdgeInsets.only(right: AppSpacing.sm + 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SkeletonBox(width: 66, height: 66, radius: 16),
                    SizedBox(height: 8),
                    SkeletonBox(width: 54, height: 10, radius: 99),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Responsive product card grid skeleton for Home featured products & Toko.
class OngkirinProductGridSkeleton extends StatelessWidget {
  final int count;

  const OngkirinProductGridSkeleton({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat daftar produk',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final columns = constraints.maxWidth < 312 || textScale >= 1.7
              ? 1
              : constraints.maxWidth >= AppSizes.wideBreakpoint
              ? 4
              : constraints.maxWidth >= AppSizes.compactBreakpoint
              ? 3
              : 2;
          const gap = AppSpacing.md;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return OngkirinShimmer(
            child: Wrap(
              spacing: gap,
              runSpacing: gap,
              children: List.generate(
                count,
                (_) => SizedBox(
                  width: width,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: const Color(0xFFE2ECE8)),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(
                          aspectRatio: 1,
                          child: SkeletonBox(height: 120, radius: 12),
                        ),
                        SizedBox(height: AppSpacing.sm),
                        SkeletonBox(height: 12, radius: 99),
                        SizedBox(height: 7),
                        FractionallySizedBox(
                          widthFactor: 0.68,
                          child: SkeletonBox(height: 11, radius: 99),
                        ),
                        SizedBox(height: 7),
                        FractionallySizedBox(
                          widthFactor: 0.45,
                          child: SkeletonBox(height: 10, radius: 99),
                        ),
                        SizedBox(height: AppSpacing.sm + 2),
                        SkeletonBox(height: 36, radius: 999),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Full Orders list skeleton modeled on the Pesanan panel of the reference board.
class OngkirinOrdersSkeleton extends StatelessWidget {
  final int count;

  const OngkirinOrdersSkeleton({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat riwayat pesanan',
      child: OngkirinShimmer(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            const SkeletonBox(height: 104, radius: AppRadii.card + 4),
            const SizedBox(height: AppSpacing.md),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              child: Row(
                children: [
                  const SkeletonBox(
                    width: 82,
                    height: 34,
                    radius: 999,
                    color: Color(0xFFBDE6D7),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const SkeletonBox(width: 96, height: 34, radius: 999),
                  const SizedBox(width: AppSpacing.sm),
                  const SkeletonBox(width: 82, height: 34, radius: 999),
                  const SizedBox(width: AppSpacing.sm),
                  const SkeletonBox(width: 82, height: 34, radius: 999),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < count; i++) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadii.card + 2),
                  border: Border.all(color: const Color(0xFFE2ECE8)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SkeletonBox(width: 52, height: 52, radius: 14),
                        SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FractionallySizedBox(
                                widthFactor: 0.72,
                                child: SkeletonBox(height: 13, radius: 99),
                              ),
                              SizedBox(height: 8),
                              FractionallySizedBox(
                                widthFactor: 0.48,
                                child: SkeletonBox(height: 11, radius: 99),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: AppSpacing.sm),
                        SkeletonBox(width: 68, height: 26, radius: 999),
                      ],
                    ),
                    SizedBox(height: AppSpacing.md),
                    FractionallySizedBox(
                      widthFactor: 0.9,
                      child: SkeletonBox(height: 11, radius: 99),
                    ),
                    SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        SkeletonBox(width: 72, height: 12, radius: 99),
                        Spacer(),
                        SkeletonBox(width: 96, height: 28, radius: 999),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm + 2),
            ],
          ],
        ),
      ),
    );
  }
}

/// Skeleton layout for OrderDetailScreen.
class OngkirinOrderDetailSkeleton extends StatelessWidget {
  const OngkirinOrderDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat detail pesanan',
      child: OngkirinShimmer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            _card(
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: SkeletonBox(height: 18, radius: 99)),
                      SizedBox(width: AppSpacing.md),
                      SkeletonBox(width: 82, height: 26, radius: 999),
                    ],
                  ),
                  SizedBox(height: AppSpacing.sm + 2),
                  FractionallySizedBox(
                    widthFactor: 0.78,
                    child: SkeletonBox(height: 12, radius: 99),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _card(
              const Column(
                children: [
                  Row(
                    children: [
                      SkeletonBox(width: 44, height: 44, radius: 12),
                      SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(height: 13, radius: 99),
                            SizedBox(height: 8),
                            FractionallySizedBox(
                              widthFactor: 0.52,
                              child: SkeletonBox(height: 11, radius: 99),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      SkeletonBox(width: 44, height: 44, radius: 12),
                      SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(height: 13, radius: 99),
                            SizedBox(height: 8),
                            FractionallySizedBox(
                              widthFactor: 0.44,
                              child: SkeletonBox(height: 11, radius: 99),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _card(
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    child: SkeletonBox(height: 12, radius: 99),
                  ),
                  SizedBox(height: AppSpacing.sm),
                  FractionallySizedBox(
                    widthFactor: 0.85,
                    child: SkeletonBox(height: 12, radius: 99),
                  ),
                  SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      SkeletonBox(width: 64, height: 14, radius: 99),
                      Spacer(),
                      SkeletonBox(width: 108, height: 18, radius: 99),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Widget child) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
      ),
      child: child,
    );
  }
}

/// Skeleton layout for AddressScreen.
class OngkirinAddressListSkeleton extends StatelessWidget {
  final int count;

  const OngkirinAddressListSkeleton({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat daftar alamat',
      child: OngkirinShimmer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            for (var i = 0; i < count; i++) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md + 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadii.card + 2),
                  border: Border.all(color: const Color(0xFFE2ECE8)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SkeletonBox(width: 92, height: 14, radius: 99),
                        Spacer(),
                        SkeletonBox(width: 68, height: 24, radius: 999),
                      ],
                    ),
                    SizedBox(height: AppSpacing.sm + 2),
                    FractionallySizedBox(
                      widthFactor: 0.55,
                      child: SkeletonBox(height: 12, radius: 99),
                    ),
                    SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: 0.9,
                      child: SkeletonBox(height: 11, radius: 99),
                    ),
                    SizedBox(height: 6),
                    FractionallySizedBox(
                      widthFactor: 0.65,
                      child: SkeletonBox(height: 11, radius: 99),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm + 2),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shipping rate comparison skeleton modeled on the left panel of the
/// skeleton loading reference board (`ui-skeleton-loading-board-reference-only.png`).
class OngkirinShippingResultsSkeleton extends StatelessWidget {
  final int count;

  const OngkirinShippingResultsSkeleton({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Sedang mencari tarif pengiriman',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OngkirinShimmer(
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: const Color(0xFFE2ECE8)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(
                    widthFactor: 0.72,
                    child: SkeletonBox(height: 12, radius: 99),
                  ),
                  SizedBox(height: 8),
                  FractionallySizedBox(
                    widthFactor: 0.85,
                    child: SkeletonBox(height: 12, radius: 99),
                  ),
                  SizedBox(height: AppSpacing.md),
                  FractionallySizedBox(
                    widthFactor: 0.56,
                    child: SkeletonBox(height: 12, radius: 99),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(AppRadii.input),
              border: Border.all(color: const Color(0xFFC8E7DC)),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.teal700,
                  ),
                ),
                SizedBox(width: AppSpacing.sm + 2),
                Expanded(
                  child: Text(
                    'Sedang mencari tarif pengiriman',
                    style: TextStyle(
                      color: AppColors.navy900,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          OngkirinShimmer(
            child: Column(
              children: List.generate(
                count,
                (_) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: const Color(0xFFE2ECE8)),
                    ),
                    child: const Row(
                      children: [
                        SkeletonBox(width: 44, height: 44, radius: 12),
                        SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FractionallySizedBox(
                                widthFactor: 0.65,
                                child: SkeletonBox(height: 13, radius: 99),
                              ),
                              SizedBox(height: 7),
                              FractionallySizedBox(
                                widthFactor: 0.45,
                                child: SkeletonBox(height: 10, radius: 99),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: AppSpacing.sm),
                        SkeletonBox(width: 72, height: 28, radius: 10),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
