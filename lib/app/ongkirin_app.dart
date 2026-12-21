import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/theme/app_theme.dart';
import '../features/api_setup/api_setup_screen.dart';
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

  @override
  void initState() {
    super.initState();
    _dependencies = AppDependencies.compose(authClient: widget.authClient);
    _sessionSubscription = _dependencies.supabase.sessionChanges.listen((_) {
      _dependencies.commerce.clearAccountData();
      _dependencies.orders.clearForAccountChange();
      _dependencies.addresses.clearForAccountChange();
      _dependencies.account.clearForAccountChange();
      _dependencies.payment.clearForAccountChange();
      _dependencies.checkoutV2.clearForAccountChange();
    });
    unawaited(_dependencies.supabase.restoreSession());
    _dependencies.calculator.loadSavedApiKey();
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
        onOpenApiSetup: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                ApiSetupScreen(controller: _dependencies.calculator),
          ),
        ),
      ),
    );
  }
}
