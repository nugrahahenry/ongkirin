import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';

/// Friendly pre-permission explanation sheet for device location access,
/// modeled on Phase 3.6.6 (`ui-permission-location.png`).
///
/// Uses the normalized preview derivative (`state-permission-location-512.webp`)
/// with a clean icon fallback if the asset cannot load.
class LocationPermissionSheet extends StatelessWidget {
  final VoidCallback onAllow;
  final VoidCallback onManual;

  const LocationPermissionSheet({
    super.key,
    required this.onAllow,
    required this.onManual,
  });

  static const assetPath = 'assets/states/state-permission-location-512.webp';

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.sheet),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 520),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm + 2,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.slate200,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.md,
                    horizontal: AppSpacing.lg,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFDFF4EC),
                        Color(0xFFF3FAF7),
                        Color(0xFFFFF8EC),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(AppRadii.card + 4),
                    border: Border.all(color: const Color(0xFFCDE7DD)),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 210),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Image.asset(
                          assetPath,
                          fit: BoxFit.contain,
                          semanticLabel:
                              'Rin dan Kardus Rin menampilkan pin lokasi',
                          errorBuilder: (_, _, _) => Container(
                            decoration: const BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.my_location_rounded,
                              color: AppColors.teal700,
                              size: 64,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const Text(
                  'Izinkan akses lokasi?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs + 2),
                const Text(
                  'Kami memakai lokasi perangkat untuk membantu mengisi kota atau kecamatan pengiriman dengan cepat.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.slate500,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.slate50,
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    border: Border.all(color: const Color(0xFFE2ECE8)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _PrivacyPoint(
                        icon: Icons.touch_app_outlined,
                        text: 'Hanya dipakai saat kamu menekan deteksi lokasi.',
                      ),
                      SizedBox(height: AppSpacing.sm),
                      _PrivacyPoint(
                        icon: Icons.shield_outlined,
                        text:
                            'Tidak melacak lokasi secara terus-menerus di latar belakang.',
                      ),
                      SizedBox(height: AppSpacing.sm),
                      _PrivacyPoint(
                        icon: Icons.search_rounded,
                        text:
                            'Kamu tetap bisa mencari kota atau kecamatan secara manual.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  height: AppSizes.primaryActionMinHeight,
                  child: FilledButton.icon(
                    onPressed: onAllow,
                    icon: const Icon(Icons.my_location_rounded, size: 19),
                    label: const Text('Izinkan lokasi'),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  height: AppSizes.minTouch,
                  child: OutlinedButton(
                    onPressed: onManual,
                    child: const Text('Cari secara manual'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyPoint extends StatelessWidget {
  final IconData icon;
  final String text;

  const _PrivacyPoint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.teal700),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.navy900,
              fontSize: 12.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows the pre-permission location sheet and returns `true` only if the
/// user explicitly chooses to proceed with browser/OS geolocation.
Future<bool> showLocationPermissionSheet(BuildContext context) async {
  final allowed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Align(
      alignment: Alignment.bottomCenter,
      child: LocationPermissionSheet(
        onAllow: () => Navigator.of(sheetContext).pop(true),
        onManual: () => Navigator.of(sheetContext).pop(false),
      ),
    ),
  );
  return allowed == true;
}
