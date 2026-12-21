import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../payment/payment_controller.dart';

class PaymentScreen extends StatefulWidget {
  final String orderId;
  final PaymentController controller;
  final int total;

  const PaymentScreen({
    super.key,
    required this.orderId,
    required this.controller,
    required this.total,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.createPayment(widget.orderId);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return Scaffold(
          appBar: OngkirinHeader(
            title: 'Pembayaran',
            light: true,
            onBack: () => Navigator.of(context).pop(),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                _buildPaymentIntro(),
                const SizedBox(height: AppSpacing.md),
                _buildSummary(),
                const SizedBox(height: AppSpacing.lg),
                _buildState(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaymentIntro() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline_rounded, color: AppColors.teal700, size: 28),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Midtrans Sandbox',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: AppSpacing.xs),
                Text(
                  'Metode pembayaran dipilih di halaman penyedia setelah sesi order terverifikasi.',
                  style: TextStyle(color: AppColors.slate500, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rincian pembayaran',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total pesanan',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  OngkirinFormatters.idr(widget.total),
                  style: const TextStyle(
                    color: AppColors.teal700,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildState() {
    final controller = widget.controller;
    switch (controller.state) {
      case PaymentControllerState.idle:
      case PaymentControllerState.creating:
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                CircularProgressIndicator(),
                SizedBox(height: AppSpacing.md),
                Text('Menyiapkan sesi pembayaran Sandbox...'),
              ],
            ),
          ),
        );
      case PaymentControllerState.ready:
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.teal700,
                  size: 42,
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Sesi pembayaran siap',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Midtrans Sandbox akan dibuka hanya setelah backend mengonfirmasi redirect yang aman.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.slate500, height: 1.4),
                ),
                const SizedBox(height: AppSpacing.lg),
                PrimaryAction(
                  label: 'Buka Midtrans Sandbox',
                  icon: Icons.open_in_new_rounded,
                  onPressed: controller.launchSandboxRedirect,
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: () => controller.refreshStatus(),
                  child: const Text('Cek status'),
                ),
              ],
            ),
          ),
        );
      case PaymentControllerState.verifying:
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                const Icon(
                  Icons.sync_rounded,
                  color: AppColors.warning,
                  size: 42,
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Memeriksa status pembayaran',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  controller.errorMessage ??
                      'Status terakhir dipertahankan sampai backend memberi hasil baru.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.slate500,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton(
                  onPressed: () => controller.refreshStatus(),
                  child: const Text('Cek status lagi'),
                ),
              ],
            ),
          ),
        );
      case PaymentControllerState.unavailable:
        return FeatureUnavailablePanel(
          title: 'Pembayaran Sandbox belum diaktifkan',
          message:
              controller.errorMessage ?? 'Gate payment_sandbox masih tertutup.',
        );
      case PaymentControllerState.error:
        return EmptyState(
          title: 'Pembayaran belum dapat diproses',
          message:
              controller.errorMessage ??
              'Coba lagi setelah status order direkonsiliasi.',
          icon: Icons.error_outline_rounded,
          onAction: () => controller.createPayment(widget.orderId),
          actionLabel: 'Coba lagi',
        );
    }
  }
}
