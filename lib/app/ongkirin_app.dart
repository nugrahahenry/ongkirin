import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/theme/app_theme.dart';
import '../data/services/supabase_rest_service.dart';
import '../features/api_setup/api_setup_screen.dart';
import '../features/payment/payment_success_screen.dart';
import 'app_dependencies.dart';
import 'app_shell.dart';

class OngkirinApp extends StatefulWidget {
  final SupabaseClient? authClient;

  const OngkirinApp({super.key, this.authClient});

  @override
  State<OngkirinApp> createState() => _OngkirinAppState();
}

class _OngkirinAppState extends State<OngkirinApp> {
  late final AppDependencies _dependencies;
  late final StreamSubscription _sessionSubscription;
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _dependencies = AppDependencies.compose(authClient: widget.authClient);
    String? cartOwner;
    _sessionSubscription = _dependencies.supabase.sessionChanges.listen((
      session,
    ) {
      if (session != null && cartOwner == session.userId) return;
      cartOwner = session?.userId;
      _dependencies.commerce.clearAccountData();
      _dependencies.orders.clearForAccountChange();
      _dependencies.addresses.clearForAccountChange();
      _dependencies.account.clearForAccountChange();
      _dependencies.payment.clearForAccountChange();
      _dependencies.checkoutV2.clearForAccountChange();
      if (session != null) unawaited(_dependencies.commerce.refreshCart());
    });
    unawaited(_dependencies.supabase.restoreSession());
    _dependencies.calculator.loadSavedApiKey();
    unawaited(_reconcilePaymentCallback(Uri.base));
  }

  Future<void> _reconcilePaymentCallback(Uri uri) async {
    final merchantOrderId = uri.queryParameters['order_id']?.trim() ?? '';
    final transactionStatus =
        uri.queryParameters['transaction_status']?.trim().toLowerCase() ?? '';
    if (merchantOrderId.isEmpty || transactionStatus.isEmpty) return;
    if (!const {
      'capture',
      'settlement',
      'pending',
      'deny',
      'cancel',
      'expire',
    }.contains(transactionStatus)) {
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    _scaffoldMessengerKey.currentState?.showSnackBar(
      const SnackBar(content: Text('Memeriksa settlement Midtrans Sandbox...')),
    );
    try {
      await _dependencies.supabase.restoreSession();
      final orders = await _dependencies.supabase.fetchOrders();
      final order = orders.firstWhere(
        (candidate) => candidate.invoiceNumber == merchantOrderId,
        orElse: () => throw StateError('order_not_found'),
      );
      final result = await _dependencies.supabase.refreshPaymentStatusV2(
        order.id,
      );
      if (!mounted) return;
      if (result.isConfirmed) {
        final navigator = _navigatorKey.currentState;
        if (navigator != null) {
          await navigator.push(
            MaterialPageRoute(
              builder: (_) => PaymentSuccessScreen(
                total: order.total,
                invoiceNumber: order.invoiceNumber,
                onBackToOrder: () => navigator.pop(),
                onBackToHome: () => navigator.pop(),
              ),
            ),
          );
          return;
        }
      }
      _scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            result.isConfirmed
                ? 'Pembayaran berhasil dikonfirmasi oleh Midtrans Sandbox.'
                : 'Callback pembayaran diterima. Status masih ${result.providerStatus ?? transactionStatus}.',
          ),
        ),
      );
    } on SupabaseRestException {
      if (!mounted) return;
      _scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            'Status pembayaran belum bisa diperbarui. Cek lagi di Pesanan.',
          ),
        ),
      );
    } on Object {
      if (!mounted) return;
      _scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Buka Pesanan untuk memeriksa status pembayaran.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    unawaited(_sessionSubscription.cancel());
    _dependencies.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ongkirin',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      theme: AppTheme.light,
      home: AppShell(
        calculatorController: _dependencies.calculator,
        catalogController: _dependencies.catalog,
        commerceController: _dependencies.commerce,
        service: _dependencies.supabase,
        ordersController: _dependencies.orders,
        addressController: _dependencies.addresses,
        accountController: _dependencies.account,
        paymentController: _dependencies.payment,
        checkoutController: _dependencies.checkoutV2,
        onOpenApiSetup: () => _navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) =>
                ApiSetupScreen(controller: _dependencies.calculator),
          ),
        ),
      ),
    );
  }
}
