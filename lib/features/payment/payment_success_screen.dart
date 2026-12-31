import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';

class PaymentSuccessScreen extends StatelessWidget {
  final int total;
  final bool storeCredit;
  final String? invoiceNumber;
  final VoidCallback onBackToOrder;
  final VoidCallback onBackToHome;

  const PaymentSuccessScreen({
    super.key,
    required this.total,
    this.storeCredit = false,
    this.invoiceNumber,
    required this.onBackToOrder,
    required this.onBackToHome,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Pembayaran berhasil',
        light: true,
        onBack: onBackToOrder,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: .94, end: 1),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Card(
                  color: AppColors.successSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      children: [
                        const OngkirinBrandMark(
                          compact: true,
                          showWordmark: false,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          width: 76,
                          height: 76,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 48,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text(
                          'Pembayaran berhasil',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.navy900,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          storeCredit
                              ? 'Saldo Ongkirin sudah digunakan. Pesananmu sedang diproses.'
                              : 'Pembayaranmu sudah dikonfirmasi melalui Midtrans Sandbox. Lihat perkembangan pesanan di halaman detail.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.slate500,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(180),
                            borderRadius: BorderRadius.circular(AppRadii.card),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.receipt_long_rounded,
                                color: AppColors.teal700,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              const Expanded(
                                child: Text(
                                  'Total dibayar',
                                  style: TextStyle(
                                    color: AppColors.slate500,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                OngkirinFormatters.idr(total),
                                style: const TextStyle(
                                  color: AppColors.navy900,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (invoiceNumber?.trim().isNotEmpty == true) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(180),
                              borderRadius: BorderRadius.circular(
                                AppRadii.card,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.confirmation_number_outlined,
                                  color: AppColors.teal700,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                const Expanded(
                                  child: Text(
                                    'Nomor pesanan',
                                    style: TextStyle(
                                      color: AppColors.slate500,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    invoiceNumber!,
                                    textAlign: TextAlign.end,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.navy900,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: onBackToOrder,
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: const Text('Lihat detail pesanan'),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: onBackToHome,
                            icon: const Icon(Icons.home_outlined),
                            label: const Text('Kembali ke beranda'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
