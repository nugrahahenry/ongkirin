import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/ongkirin_components.dart';

/// Identifies the three proposed signature post-event experiences.
///
/// These are isolated UI shells only. Actual route wiring to login, logout,
/// and verified payment events is deferred until Codex confirms E2E freeze.
enum SignatureExperienceKind {
  welcomeAboard,
  seeYouAgain,
  transactionConfirmed,
}

/// Immutable presentation data for [SignatureExperienceShell].
///
/// All values must be supplied by the host or an explicitly labeled local test
/// fixture. Never invent order IDs, amounts, or payment statuses here.
@immutable
class SignatureExperienceViewModel {
  final SignatureExperienceKind kind;
  final String? displayName;
  final String? referenceLabel;
  final String? amountLabel;
  final String primaryActionLabel;
  final String? secondaryActionLabel;
  final String? posterAssetPath;
  final bool hasApproved3dMedia;

  const SignatureExperienceViewModel({
    required this.kind,
    this.displayName,
    this.referenceLabel,
    this.amountLabel,
    required this.primaryActionLabel,
    this.secondaryActionLabel,
    this.posterAssetPath,
    this.hasApproved3dMedia = false,
  });

  String get badgeLabel => switch (kind) {
    SignatureExperienceKind.welcomeAboard => 'SESI AKTIF',
    SignatureExperienceKind.seeYouAgain => 'SESI DITUTUP',
    SignatureExperienceKind.transactionConfirmed => 'TERVERIFIKASI',
  };

  String get title => switch (kind) {
    SignatureExperienceKind.welcomeAboard =>
      displayName != null && displayName!.trim().isNotEmpty
          ? 'Selamat datang, ${displayName!.trim()}!'
          : 'Selamat datang di Ongkirin!',
    SignatureExperienceKind.seeYouAgain => 'Sampai jumpa lagi',
    SignatureExperienceKind.transactionConfirmed => 'Pembayaran terkonfirmasi',
  };

  String get message => switch (kind) {
    SignatureExperienceKind.welcomeAboard =>
      'Akun kamu siap digunakan untuk mengelola keranjang, alamat, dan riwayat pesanan.',
    SignatureExperienceKind.seeYouAgain =>
      'Sesi akun sudah ditutup dengan aman dan data privat pada perangkat ini telah dibersihkan.',
    SignatureExperienceKind.transactionConfirmed =>
      'Pembayaran pesanan telah terverifikasi oleh server. Simpan nomor referensi berikut untuk pelacakan.',
  };

  String get storyboardTitle => switch (kind) {
    SignatureExperienceKind.welcomeAboard => 'Welcome Aboard — Login Success',
    SignatureExperienceKind.seeYouAgain => 'See You Again — Logout Success',
    SignatureExperienceKind.transactionConfirmed =>
      'Transaction Confirmed — Payment Success',
  };

  IconData get fallbackIcon => switch (kind) {
    SignatureExperienceKind.welcomeAboard => Icons.waving_hand_outlined,
    SignatureExperienceKind.seeYouAgain => Icons.logout_rounded,
    SignatureExperienceKind.transactionConfirmed => Icons.verified_outlined,
  };

  Color get accentColor => switch (kind) {
    SignatureExperienceKind.welcomeAboard => AppColors.teal700,
    SignatureExperienceKind.seeYouAgain => AppColors.navy900,
    SignatureExperienceKind.transactionConfirmed => AppColors.success,
  };

  /// Stage surface tint aligned with v1.1 AUTH-MOTION-PRODUCTION-SPEC &
  /// PAYMENT-SUCCESS-PROPOSAL (mint for login, warm studio for logout,
  /// soft green surface for verified payment).
  Color get stageSurface => switch (kind) {
    SignatureExperienceKind.welcomeAboard => AppColors.mint,
    SignatureExperienceKind.seeYouAgain => UiPalette.studio,
    SignatureExperienceKind.transactionConfirmed => AppColors.successSurface,
  };

  String get stageBackgroundAsset => switch (kind) {
    SignatureExperienceKind.seeYouAgain =>
      'assets/brand/motifs/brand-bg-editorial-journey-warm.png',
    SignatureExperienceKind.welcomeAboard ||
    SignatureExperienceKind.transactionConfirmed =>
      'assets/brand/motifs/brand-bg-header-wave-mint.png',
  };

  String get stageTag => switch (kind) {
    SignatureExperienceKind.welcomeAboard => 'WELCOME ABOARD',
    SignatureExperienceKind.seeYouAgain => 'SEE YOU AGAIN',
    SignatureExperienceKind.transactionConfirmed => 'PAYMENT VERIFIED',
  };

  String get stageTitle => switch (kind) {
    SignatureExperienceKind.welcomeAboard => 'Siap beraktivitas',
    SignatureExperienceKind.seeYouAgain => 'Sampai bertemu lagi',
    SignatureExperienceKind.transactionConfirmed => 'Terkonfirmasi server',
  };

  List<String> get storyboardBeats => switch (kind) {
    SignatureExperienceKind.welcomeAboard => const [
      'Arrival',
      'Reveal',
      'Hold',
    ],
    SignatureExperienceKind.seeYouAgain => const [
      'Warm turn',
      'Farewell wave',
      'Hold',
    ],
    SignatureExperienceKind.transactionConfirmed => const [
      'Verify',
      'Confirm',
      'Hold',
    ],
  };

  Color get accentSurface => switch (kind) {
    SignatureExperienceKind.welcomeAboard => AppColors.mint,
    SignatureExperienceKind.seeYouAgain => UiPalette.studio,
    SignatureExperienceKind.transactionConfirmed => AppColors.successSurface,
  };

  String get propNote => switch (kind) {
    SignatureExperienceKind.welcomeAboard =>
      'Rigged Rin + Kardus Rin tertutup + parcel prop terpisah.',
    SignatureExperienceKind.seeYouAgain =>
      'Rigged Rin + Kardus Rin tertutup + parcel prop terpisah (tanpa nuansa gagal/sedih).',
    SignatureExperienceKind.transactionConfirmed =>
      'Rigged Rin + Kardus Rin tertutup + receipt prop terpisah (bukan status pengiriman).',
  };

  /// Proposed motion spec carried from VI-02B storyboard handoff.
  static const int proposedFrameCount = 78;
  static const int proposedFps = 30;
  static const Duration proposedDuration = Duration(milliseconds: 2600);
}

/// Isolated, accessible UI shell for the three signature motion experiences.
///
/// Honors `MediaQuery.disableAnimations` (reduced motion) and uses an honest
/// static poster/icon fallback until approved 3D modeled, rigged, keyframed
/// media (e.g. sealed Kardus Rin + separate parcel prop) is delivered and
/// approved. This widget never simulates 3D with CSS or 2D image tweens and
/// never blocks navigation on animation completion.
class SignatureExperienceShell extends StatefulWidget {
  final SignatureExperienceViewModel viewModel;
  final VoidCallback onPrimaryAction;
  final VoidCallback? onSecondaryAction;
  final bool showProductionMetadata;

  const SignatureExperienceShell({
    super.key,
    required this.viewModel,
    required this.onPrimaryAction,
    this.onSecondaryAction,
    this.showProductionMetadata = false,
  });

  @override
  State<SignatureExperienceShell> createState() =>
      _SignatureExperienceShellState();
}

class _SignatureExperienceShellState extends State<SignatureExperienceShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  late final Animation<double> _badgeScale;
  int _activeBeat = 2;

  SignatureExperienceViewModel get viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    final curved = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _fade = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(curved);
    _badgeScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.2, 1.0, curve: Curves.easeOutBack),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entranceController.value = 1.0;
    } else if (!_entranceController.isCompleted &&
        !_entranceController.isAnimating) {
      _entranceController.forward();
    }
  }

  @override
  void didUpdateWidget(covariant SignatureExperienceShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel.kind != widget.viewModel.kind) {
      _activeBeat = 2;
      if (MediaQuery.disableAnimationsOf(context)) {
        _entranceController.value = 1.0;
      } else {
        _entranceController.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 6),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: BrandLogo(
                variant: BrandLogoVariant.horizontal,
                width: 148,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            _MediaStage(
              viewModel: viewModel,
              reduceMotion: reduceMotion,
              activeBeat: _activeBeat,
              onSelectBeat: (index) => setState(() => _activeBeat = index),
            ),
            const SizedBox(height: AppSpacing.lg),
            ScaleTransition(
              scale: reduceMotion
                  ? const AlwaysStoppedAnimation(1.0)
                  : _badgeScale,
              child: Align(
                alignment: Alignment.center,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: viewModel.accentSurface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: viewModel.accentColor.withAlpha(55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: viewModel.accentColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          viewModel.badgeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: viewModel.accentColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .55,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Semantics(
              header: true,
              child: Text(
                viewModel.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.navy900,
                  fontSize: 24,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              viewModel.message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.slate500,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            if (_hasSummaryDetails) ...[
              const SizedBox(height: AppSpacing.lg),
              _SummaryBox(
                referenceLabel: viewModel.referenceLabel,
                amountLabel: viewModel.amountLabel,
              ),
            ],
            if (widget.showProductionMetadata) ...[
              const SizedBox(height: AppSpacing.md),
              _MotionStatusNote(
                storyboardTitle: viewModel.storyboardTitle,
                propNote: viewModel.propNote,
                reduceMotion: reduceMotion,
                hasApproved3dMedia: viewModel.hasApproved3dMedia,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.primaryActionMinHeight,
              ),
              child: FilledButton(
                onPressed: widget.onPrimaryAction,
                child: Text(
                  viewModel.primaryActionLabel,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            if (viewModel.secondaryActionLabel != null &&
                widget.onSecondaryAction != null) ...[
              const SizedBox(height: AppSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSizes.minTouch),
                child: OutlinedButton(
                  onPressed: widget.onSecondaryAction,
                  child: Text(
                    viewModel.secondaryActionLabel!,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: viewModel.stageSurface.withAlpha(110),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.formMaxWidth,
              ),
              child: reduceMotion
                  ? card
                  : FadeTransition(
                      opacity: _fade,
                      child: SlideTransition(position: _slide, child: card),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  bool get _hasSummaryDetails =>
      (viewModel.referenceLabel?.trim().isNotEmpty ?? false) ||
      (viewModel.amountLabel?.trim().isNotEmpty ?? false);
}

class _MediaStage extends StatelessWidget {
  final SignatureExperienceViewModel viewModel;
  final bool reduceMotion;
  final int activeBeat;
  final ValueChanged<int> onSelectBeat;

  const _MediaStage({
    required this.viewModel,
    required this.reduceMotion,
    required this.activeBeat,
    required this.onSelectBeat,
  });

  @override
  Widget build(BuildContext context) {
    final posterPath = viewModel.posterAssetPath;
    final showStaticPoster =
        posterPath != null &&
        posterPath.trim().isNotEmpty &&
        (reduceMotion || !viewModel.hasApproved3dMedia);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final maxStage = textScale >= 1.6 ? 200.0 : 280.0;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxStage),
        child: AspectRatio(
          aspectRatio: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: viewModel.stageSurface,
              borderRadius: BorderRadius.circular(AppRadii.card + 4),
              border: Border.all(
                color: viewModel.accentColor.withAlpha(42),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: viewModel.accentColor.withAlpha(16),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.card + 4),
              child: showStaticPoster
                  ? AssetArtwork(
                      assetPath: posterPath,
                      semanticLabel: viewModel.storyboardTitle,
                      fit: BoxFit.contain,
                      fallbackBuilder: (_) => _FallbackPoster(
                        viewModel: viewModel,
                        activeBeat: activeBeat,
                        onSelectBeat: onSelectBeat,
                      ),
                    )
                  : _FallbackPoster(
                      viewModel: viewModel,
                      activeBeat: activeBeat,
                      onSelectBeat: onSelectBeat,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FallbackPoster extends StatelessWidget {
  final SignatureExperienceViewModel viewModel;
  final int activeBeat;
  final ValueChanged<int> onSelectBeat;

  const _FallbackPoster({
    required this.viewModel,
    required this.activeBeat,
    required this.onSelectBeat,
  });

  @override
  Widget build(BuildContext context) {
    final beats = viewModel.storyboardBeats;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: Opacity(
            opacity: .34,
            child: Image.asset(
              viewModel.stageBackgroundAsset,
              fit: BoxFit.cover,
              alignment: Alignment.bottomRight,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(225),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: viewModel.accentColor.withAlpha(42),
                    ),
                  ),
                  child: Text(
                    viewModel.stageTag,
                    style: TextStyle(
                      color: viewModel.accentColor,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .6,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const OngkirinParcelIllustration(compact: true),
                        const SizedBox(height: 6),
                        Text(
                          viewModel.stageTitle,
                          style: const TextStyle(
                            color: AppColors.navy900,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < beats.length; i++)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: InkWell(
                                  onTap: () => onSelectBeat(i),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Tooltip(
                                    message: beats[i],
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      width: i == activeBeat ? 18 : 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: i == activeBeat
                                            ? viewModel.accentColor
                                            : AppColors.slate200,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              viewModel.fallbackIcon,
                              size: 16,
                              color: viewModel.accentColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Fallback statis · aset 3D belum terpasang',
                              style: TextStyle(
                                color: viewModel.accentColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryBox extends StatelessWidget {
  final String? referenceLabel;
  final String? amountLabel;

  const _SummaryBox({this.referenceLabel, this.amountLabel});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          if (referenceLabel != null && referenceLabel!.trim().isNotEmpty)
            _SummaryRow(label: 'Referensi', value: referenceLabel!.trim()),
          if ((referenceLabel?.trim().isNotEmpty ?? false) &&
              (amountLabel?.trim().isNotEmpty ?? false))
            const SizedBox(height: AppSpacing.sm),
          if (amountLabel != null && amountLabel!.trim().isNotEmpty)
            _SummaryRow(
              label: 'Total terverifikasi',
              value: amountLabel!.trim(),
            ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.md,
      runSpacing: 4,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.slate500, fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.navy900,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _MotionStatusNote extends StatelessWidget {
  final String storyboardTitle;
  final String propNote;
  final bool reduceMotion;
  final bool hasApproved3dMedia;

  const _MotionStatusNote({
    required this.storyboardTitle,
    required this.propNote,
    required this.reduceMotion,
    required this.hasApproved3dMedia,
  });

  @override
  Widget build(BuildContext context) {
    final modeLabel = reduceMotion
        ? 'Mode reduced motion aktif — menampilkan poster statis.'
        : hasApproved3dMedia
        ? 'Media 3D terverifikasi siap diputar satu kali (tanpa audio).'
        : 'Menunggu aset 3D resmi (768×768, 2,6 dtk / 30 FPS / 78 frame, satu kali tanpa audio). $propNote';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.infoSurface,
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: AppColors.info.withAlpha(45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.info,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              '$storyboardTitle\n$modeLabel',
              style: const TextStyle(
                color: AppColors.navy900,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Presents the [SignatureExperienceShell] as a dismissible, reduced-motion-safe
/// dialog after a verified login (`welcomeAboard`) or logout (`seeYouAgain`).
Future<void> showSignatureExperienceDialog({
  required BuildContext context,
  required SignatureExperienceKind kind,
  String? displayName,
  String? primaryActionLabel,
}) async {
  final poster = switch (kind) {
    SignatureExperienceKind.welcomeAboard =>
      'assets/hero/rin-auth-branded-512.webp',
    SignatureExperienceKind.seeYouAgain =>
      'assets/hero/rin-account-branded-512.webp',
    SignatureExperienceKind.transactionConfirmed =>
      'assets/states/state-order-success-512.webp',
  };
  final label =
      primaryActionLabel ??
      switch (kind) {
        SignatureExperienceKind.welcomeAboard => 'Mulai gunakan',
        SignatureExperienceKind.seeYouAgain => 'Selesai',
        SignatureExperienceKind.transactionConfirmed => 'Lihat pesanan',
      };
  final reduced = MediaQuery.disableAnimationsOf(context);
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: const Color(0x660F172A),
    transitionDuration: reduced
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) => SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Material(
              color: Colors.transparent,
              child: SignatureExperienceShell(
                viewModel: SignatureExperienceViewModel(
                  kind: kind,
                  displayName: displayName,
                  primaryActionLabel: label,
                  posterAssetPath: poster,
                  hasApproved3dMedia: false,
                ),
                onPrimaryAction: () => Navigator.of(dialogContext).pop(),
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (_, animation, _, child) {
      if (reduced) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
