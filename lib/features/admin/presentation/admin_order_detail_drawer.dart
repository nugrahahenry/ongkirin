import 'package:flutter/material.dart';

import '../../../data/models/order_detail.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Read-only Order Detail drawer modeled on AD-03 v0.3 (`order-review-1440.png`).
///
/// Zero PII by default (`ADM-PII` requires separate opt-in authorization).
/// Zero payment mutations, zero manual mark-paid, zero Midtrans/RajaOngkir calls.
Future<void> showAdminOrderDetailDrawer({
  required BuildContext context,
  required AdminOrderScenario scenario,
  FocusNode? returnFocusNode,
}) {
  return showAdminDrawer(
    context: context,
    eyebrow: 'Pratinjau · tidak terhubung',
    title: 'Detail pesanan',
    returnFocusNode: returnFocusNode,
    body: _AdminOrderDetailBody(scenario: scenario),
    footer: Align(
      alignment: Alignment.centerRight,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(96, 44),
          foregroundColor: AdminTokens.ink,
          side: const BorderSide(color: AdminTokens.borderStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AdminTokens.controlRadius),
          ),
        ),
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Tutup'),
      ),
    ),
  );
}

AdminPillTone adminOrderTone(OrderStatusGroup group) {
  return switch (group) {
    OrderStatusGroup.pending => AdminPillTone.warning,
    OrderStatusGroup.processing => AdminPillTone.info,
    OrderStatusGroup.completed => AdminPillTone.success,
    OrderStatusGroup.cancelled => AdminPillTone.neutral,
    OrderStatusGroup.review => AdminPillTone.danger,
  };
}

class _AdminOrderDetailBody extends StatelessWidget {
  const _AdminOrderDetailBody({required this.scenario});

  final AdminOrderScenario scenario;

  @override
  Widget build(BuildContext context) {
    final tone = adminOrderTone(scenario.statusGroup);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AdminTokens.warningBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF5D8A8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Skenario classifier (bukan pesanan nyata).',
                style: TextStyle(
                  color: AdminTokens.warningFg,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AdminStatusPill(
                    label: scenario.displayLabel,
                    tone: tone,
                    compact: true,
                  ),
                  Text(
                    'order: ${scenario.orderStatus} · payment: ${scenario.paymentStatus}',
                    style: const TextStyle(
                      color: AdminTokens.inkSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'fulfillment_review: ${scenario.fulfillmentReview} · verified (input skenario): ${scenario.verified} · canResumePayment: ${scenario.canResumePayment} · cancellationConfirmed: ${scenario.cancellationConfirmed}',
                style: const TextStyle(
                  color: AdminTokens.muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Resumability/verification memerlukan kontrak server; bukan field baru OrderSummary.',
                style: TextStyle(color: AdminTokens.muted, fontSize: 11.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const AdminSectionHeader(
          icon: Icons.receipt_long_rounded,
          title: 'Informasi pesanan',
          subtitle: 'Ringkasan invoice, jadwal pembayaran, dan layanan kurir.',
        ),
        const SizedBox(height: 12),
        _gridPairs(const [
          (Icons.tag_rounded, 'Invoice number', '—'),
          (Icons.fingerprint_rounded, 'ID pesanan', '—'),
          (Icons.flag_outlined, 'Status pesanan', '—'),
          (Icons.payments_outlined, 'Payment status', '—'),
          (Icons.history_rounded, 'Checkout version', '—'),
          (Icons.timer_outlined, 'Payment expires at (WIB)', '—'),
          (Icons.calendar_today_outlined, 'Created at (WIB)', '—'),
          (Icons.local_shipping_outlined, 'Kurir', '—'),
          (Icons.miscellaneous_services_outlined, 'Layanan', '—'),
          (Icons.schedule_rounded, 'Estimasi kurir', '—'),
        ]),
        const SizedBox(height: 18),
        const AdminSectionHeader(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Rincian biaya',
          subtitle: 'Subtotal produk, ongkos kirim, dan total tagihan.',
          tint: Color(0xFFFFF4DE),
          iconColor: Color(0xFFB45309),
        ),
        const SizedBox(height: 12),
        _gridPairs(const [
          (Icons.shopping_bag_outlined, 'Subtotal', '—'),
          (Icons.local_shipping_outlined, 'Ongkos kirim', '—'),
          (Icons.receipt_outlined, 'Total', '—'),
        ]),
        const SizedBox(height: 18),
        const AdminNoticeBanner(
          title: 'Data penerima disembunyikan',
          message:
              'Nama penerima, telepon, dan alamat pengiriman (PII) tidak ditampilkan secara default dan memerlukan otorisasi terpisah ADM-PII pada tahap A4.',
          icon: Icons.lock_outline_rounded,
          tone: AdminPillTone.teal,
        ),
      ],
    );
  }

  Widget _gridPairs(List<(IconData, String, String)> pairs) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final cols = constraints.maxWidth >= 340 && scale < 1.5 ? 2 : 1;
        const gap = 10.0;
        final itemWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final pair in pairs)
              SizedBox(
                width: itemWidth,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AdminTokens.surfaceMuted,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: AdminTokens.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(pair.$1, size: 16, color: AdminTokens.teal),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pair.$2,
                              style: const TextStyle(
                                color: AdminTokens.muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              pair.$3,
                              style: const TextStyle(
                                color: AdminTokens.ink,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
