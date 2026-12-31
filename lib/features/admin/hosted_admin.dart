import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../data/models/supabase_session.dart';
import '../../data/repositories/admin_read_repository.dart';
import '../../data/repositories/seller_repository.dart';
import '../../data/services/supabase_rest_service.dart';
import 'presentation/admin_local_workspace.dart';

/// The regular app session is the only way into this workspace.
class HostedAdmin extends StatefulWidget {
  const HostedAdmin({super.key, required this.service});

  final SupabaseRestService service;

  @override
  State<HostedAdmin> createState() => _HostedAdminState();
}

class _HostedAdminState extends State<HostedAdmin> {
  late final String? _owner;
  late final AdminReadRepository _repository;
  late final StreamSubscription<SupabaseSession?> _auth;
  late Future<Set<String>> _capabilities;
  bool _closed = false;

  SupabaseSession? _readSession() {
    final current = widget.service.session;
    if (!mounted || _closed || current?.userId != _owner) return null;
    return current;
  }

  @override
  void initState() {
    super.initState();
    _owner = widget.service.session?.userId;
    _repository = AdminReadRepository(
      client: widget.service.client,
      readSession: _readSession,
      origin: Uri.parse(SupabaseConfig.projectUrl),
      publishableKey: SupabaseConfig.publishableKey,
      enabled: SupabaseConfig.hostedAdmin && widget.service.usesSdkAuth,
    );
    _auth = widget.service.sessionChanges.listen((session) {
      if (session == null || session.userId != _owner) _close();
    });
    _capabilities = _admit();
  }

  Future<Set<String>> _admit() async {
    final result = await _repository.fetchCapabilities();
    if (_readSession() == null) throw AdminReadFailure.authRequired;
    return result.data;
  }

  void _close() {
    if (!mounted || _closed) return;
    _closed = true;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final nav = Navigator.of(context);
    nav.popUntil((current) => current == route || current.isFirst);
    if (route.isCurrent && !route.isFirst) nav.pop();
  }

  Future<void> _signOut() async {
    if (_readSession() == null) return _close();
    try {
      await widget.service.signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Periksa koneksi dan pastikan akun sudah keluar.'),
          ),
        );
      }
    } finally {
      _close();
    }
  }

  @override
  void dispose() {
    unawaited(_auth.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Set<String>>(
    future: _capabilities,
    builder: (context, snapshot) {
      if (snapshot.hasData && _readSession() != null) {
        return AdminLocalWorkspace(
          repository: _repository,
          capabilities: snapshot.requireData,
          onSignOut: _signOut,
          sellers: SupabaseConfig.hostedSeller
              ? SellerRepository(
                  client: widget.service.client,
                  readSession: _readSession,
                  origin: SupabaseConfig.projectUrl,
                  enabled: true,
                )
              : null,
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Panel Admin')),
        body: Center(
          child: snapshot.connectionState != ConnectionState.done
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snapshot.error == AdminReadFailure.forbidden
                          ? 'Akun ini tidak memiliki akses Admin.'
                          : 'Akses Admin belum dapat diverifikasi.',
                    ),
                    TextButton(
                      onPressed: () => setState(() => _capabilities = _admit()),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
        ),
      );
    },
  );
}
