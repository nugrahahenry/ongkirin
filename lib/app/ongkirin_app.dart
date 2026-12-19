import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../features/api_setup/api_setup_screen.dart';
import '../data/services/supabase_rest_service.dart';
import '../features/auth/auth_screen.dart';
import '../features/calculator/calculator_controller.dart';
import '../features/calculator/home_screen.dart';
import '../features/commerce/commerce_controller.dart';
import '../features/commerce/commerce_screen.dart';

class OngkirinApp extends StatefulWidget {
  const OngkirinApp({super.key});

  @override
  State<OngkirinApp> createState() => _OngkirinAppState();
}

class _OngkirinAppState extends State<OngkirinApp> {
  late final CalculatorController _controller;
  late final SupabaseRestService _supabase;
  late final CommerceController _commerce;

  @override
  void initState() {
    super.initState();
    _supabase = SupabaseRestService();
    unawaited(_supabase.restoreSession());
    _commerce = CommerceController(service: _supabase);
    _controller = CalculatorController()..loadSavedApiKey();
  }

  @override
  void dispose() {
    _controller.dispose();
    _commerce.dispose();
    _supabase.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ongkirin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => HomeScreen(
          controller: _controller,
          onOpenApiSetup: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ApiSetupScreen(controller: _controller),
            ),
          ),
          onOpenAccount: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AuthScreen(service: _supabase),
            ),
          ),
          onOpenCommerce: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CommerceScreen(controller: _commerce),
            ),
          ),
        ),
      ),
    );
  }
}
