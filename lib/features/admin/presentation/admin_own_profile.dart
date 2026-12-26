import 'package:flutter/material.dart';

import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Read-only Own Admin Profile page (`ADM-PROFILE`, disabled in A0).
///
/// Explicitly states that `UserProfile.isAdmin` is NOT server authorization.
/// Never lists other users, never edits roles, and displays no PII in preview.
class AdminOwnProfile extends StatelessWidget {
  const AdminOwnProfile({super.key, required this.phase});

  final AdminReadPhase phase;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'OPERASIONAL ONGKIRIN',
          style: TextStyle(
            color: AdminTokens.teal,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Profil admin',
          style: TextStyle(
            color: AdminTokens.ink,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Ringkasan profil milik sesi aktif sendiri (tanpa direktori pengguna atau editor role).',
          style: TextStyle(color: AdminTokens.muted, fontSize: 13.5),
        ),
        const SizedBox(height: 16),
        const AdminNoticeBanner(
          title: 'Role UI bukan bukti otorisasi',
          message:
              'UserProfile.isAdmin di klien hanya digunakan untuk presentasi. Otorisasi admin produksi wajib diverifikasi ulang oleh server pada setiap request.',
          icon: Icons.security_outlined,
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
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profil preview (offline)',
                          style: TextStyle(
                            color: AdminTokens.ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        AdminStatusPill(
                          label: 'Preview · belum terverifikasi',
                          tone: AdminPillTone.warning,
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 28, color: AdminTokens.border),
                const _ProfileField(label: 'ID pengguna', value: '—'),
                const SizedBox(height: 10),
                const _ProfileField(label: 'Nama lengkap', value: '—'),
                const SizedBox(height: 10),
                const _ProfileField(label: 'Telepon', value: '—'),
                const SizedBox(height: 10),
                const _ProfileField(
                  label: 'Role (read-only)',
                  value: '— (menunggu ADM-PROFILE / verifikasi server)',
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AdminTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AdminTokens.muted, fontSize: 11.5),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: AdminTokens.ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
