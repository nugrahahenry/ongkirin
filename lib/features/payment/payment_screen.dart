import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../payment/payment_controller.dart';
import 'payment_success_screen.dart';

class PaymentScreen extends StatefulWidget {
  final String orderId;
  final PaymentController controller;
  final int total;
  final String? invoiceNumber;
  final VoidCallback? onBackToOrder;
  final VoidCallback? onBackToHome;

  const PaymentScreen({
    super.key,
    required this.orderId,
    required this.controller,
    required this.total,
    this.invoiceNumber,
    this.onBackToOrder,
    this.onBackToHome,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with WidgetsBindingObserver {
  bool _openedSandbox = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.createPayment(widget.orderId);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_openedSandbox || !mounted) {
      return;
    }
    if (widget.controller.orderId == widget.orderId) {
      widget.controller.refreshStatus(manual: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        if (widget.controller.orderId == widget.orderId &&
            widget.controller.isConfirmed) {
          return PaymentSuccessScreen(
            total: widget.total,
            invoiceNumber: widget.invoiceNumber,
            onBackToOrder:
                widget.onBackToOrder ?? () => Navigator.of(context).pop(),
            onBackToHome:
                widget.onBackToHome ??
                () => Navigator.of(context).popUntil((route) => route.isFirst),
          );
        }
        return Scaffold(
          appBar: OngkirinHeader(
            title: 'Pembayaran',
            light: true,
            backgroundAsset:
                'assets/brand/motifs/brand-bg-header-wave-mint.png',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.xxl,
                  ),
                  children: [
                    _buildPaymentIntro(),
                    const SizedBox(height: AppSpacing.md),
                    _buildSummary(),
                    const SizedBox(height: AppSpacing.lg),
                    _buildState(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _panel(Widget child) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _statusIcon(IconData icon, {required Color color, required Color bg}) {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: 30),
    );
  }

  Widget _buildPaymentIntro() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFD8F2E8), Color(0xFFF3FAF7), Color(0xFFFFF8EC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: const Color(0xFFC8E7DC)),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal700.withAlpha(16),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
        image: const DecorationImage(
          image: AssetImage(
            'assets/brand/motifs/brand-bg-header-wave-mint.png',
          ),
          fit: BoxFit.cover,
          alignment: Alignment.topRight,
          opacity: .24,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(220),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFC8E7DC)),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.lock_outline_rounded,
              color: AppColors.teal700,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Midtrans Sandbox',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                Text(
                  'Pilih metode pembayaran di Midtrans. Setelah membayar, kembali ke Ongkirin untuk melihat status pesanan.',
                  style: TextStyle(
                    color: AppColors.slate500,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rincian pembayaran',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (widget.invoiceNumber case final String invoice) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(invoice, style: const TextStyle(color: AppColors.slate500)),
          ],
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 4,
            ),
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(AppRadii.input),
              border: Border.all(color: const Color(0xFFC8E7DC)),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                const Text(
                  'Total pesanan',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  OngkirinFormatters.idr(widget.total),
                  style: const TextStyle(
                    color: AppColors.teal700,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildState() {
    final controller = widget.controller;
    if (controller.isConfirmed) return _buildConfirmedState();
    switch (controller.state) {
      case PaymentControllerState.idle:
      case PaymentControllerState.creating:
        return _panel(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Column(
              children: [
                SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.teal700,
                  ),
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Menyiapkan sesi pembayaran Sandbox...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Jangan tutup halaman ini sampai sesi terverifikasi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.slate500, fontSize: 12.5),
                ),
              ],
            ),
          ),
        );
      case PaymentControllerState.ready:
        return _panel(
          Column(
            children: [
              _statusIcon(
                Icons.lock_outline_rounded,
                color: AppColors.teal700,
                bg: AppColors.mint,
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Sesi pembayaran siap',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                controller.errorMessage ??
                    (controller.lastRefresh != null
                        ? 'Pembayaran belum terkonfirmasi. Lanjutkan sesi yang sama atau cek status lagi.'
                        : 'Buka Midtrans Sandbox untuk membayar pesanan ini.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.slate500, height: 1.4),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryAction(
                label: 'Buka Midtrans Sandbox',
                icon: Icons.open_in_new_rounded,
                onPressed: () async {
                  final launched = await controller.launchSandboxRedirect();
                  if (mounted && launched) {
                    setState(() => _openedSandbox = true);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: AppSizes.minTouch,
                ),
                child: OutlinedButton(
                  onPressed: () => controller.refreshStatus(),
                  child: const Text('Cek status'),
                ),
              ),
            ],
          ),
        );
      case PaymentControllerState.verifying:
        return _panel(
          Column(
            children: [
              _statusIcon(
                Icons.sync_rounded,
                color: const Color(0xFFA16207),
                bg: AppColors.warningSurface,
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Memeriksa status pembayaran',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                controller.errorMessage ??
                    'Status belum berubah. Cek lagi dalam beberapa saat.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.slate500, height: 1.4),
              ),
              const SizedBox(height: AppSpacing.lg),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: AppSizes.minTouch,
                ),
                child: OutlinedButton(
                  onPressed: () => controller.refreshStatus(),
                  child: const Text('Cek status lagi'),
                ),
              ),
            ],
          ),
        );
      case PaymentControllerState.unavailable:
        return FeatureUnavailablePanel(
          title: 'Pembayaran Sandbox belum diaktifkan',
          message:
              controller.errorMessage ?? 'Pembayaran Sandbox belum tersedia.',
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

  Widget _buildConfirmedState() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.success,
              size: 46,
            ),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'Pembayaran berhasil dikonfirmasi',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Pembayaran sudah terkonfirmasi. Lihat detail pesanan untuk memantau prosesnya.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.slate500, height: 1.4),
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(
              onPressed: () => widget.controller.refreshStatus(),
              child: const Text('Periksa status lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
