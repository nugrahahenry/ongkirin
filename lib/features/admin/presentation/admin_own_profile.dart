import 'package:flutter/material.dart';

import '../../../data/models/admin_read.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Read-only Own Admin Profile page (`ADM-PROFILE`, disabled in A0).
///
/// Explicitly states that `UserProfile.isAdmin` is NOT server authorization.
/// Never lists other users, never edits roles, and displays no PII in preview.
class AdminOwnProfile extends StatelessWidget {
  const AdminOwnProfile({super.key, required this.phase, this.profile});

  final AdminReadPhase phase;
  final AdminOperatorProfile? profile;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AdminPageHeading(
          eyebrow: 'Akun Operator',
          title: 'Profil admin',
          subtitle:
              'Ringkasan identitas sesi milikmu sendiri beserta status verifikasi akses server.',
          icon: Icons.manage_accounts_rounded,
          gradient: LinearGradient(
            colors: [Color(0xFFD9F2E8), Color(0xFFF3FAF7), Color(0xFFFFFFFF)],
            stops: [0.0, 0.58, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderColor: Color(0xFFC4E4D8),
        ),
        const SizedBox(height: 16),
        const AdminNoticeBanner(
          title: 'Otorisasi diverifikasi di server',
          message:
              'Tampilan role pada aplikasi hanya membantu navigasi. Hak akses operasional produksi selalu diverifikasi ulang oleh server pada setiap permintaan.',
          icon: Icons.verified_user_outlined,
          tone: AdminPillTone.warning,
        ),
        const SizedBox(height: 16),
        if (phase == AdminReadPhase.loading)
          const AdminStatePanel(
            phase: AdminReadPhase.loading,
            title: 'Memuat profil',
            message: '',
          )
        else if (phase == AdminReadPhase.denied)
          const AdminStatePanel(
            phase: AdminReadPhase.denied,
            badgeLabel: '403 · preview',
            title: 'Contoh akses ditolak',
            message: 'Sesi tidak terverifikasi sebagai admin oleh server.',
          )
        else
          AdminCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 14,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AdminTokens.mintSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.person_outline_rounded,
                        color: AdminTokens.tealDark,
                        size: 26,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile?.fullName ?? 'Operator Ongkirin',
                          style: const TextStyle(
                            color: AdminTokens.ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AdminStatusPill(
                          label: profile == null
                              ? 'Menunggu verifikasi sesi'
                              : 'Sesi lokal terverifikasi',
                          tone: profile == null
                              ? AdminPillTone.warning
                              : AdminPillTone.success,
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 28, color: AdminTokens.border),
                _ProfileField(
                  icon: Icons.badge_outlined,
                  label: 'ID pengguna',
                  value: profile?.id ?? '—',
                ),
                const SizedBox(height: 10),
                _ProfileField(
                  icon: Icons.person_outline_rounded,
                  label: 'Nama lengkap',
                  value: profile?.fullName ?? '—',
                ),
                if (profile == null) ...[
                  const SizedBox(height: 10),
                  const _ProfileField(
                    icon: Icons.phone_outlined,
                    label: 'Nomor telepon',
                    value: '—',
                  ),
                ],
                const SizedBox(height: 10),
                _ProfileField(
                  icon: Icons.admin_panel_settings_outlined,
                  label: 'Peran operasional (baca saja)',
                  value: profile == null
                      ? '— (ditetapkan oleh server saat login)'
                      : 'Admin',
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AdminTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AdminTokens.mintSoft,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: AdminTokens.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AdminTokens.muted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: AdminTokens.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
