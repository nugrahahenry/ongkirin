import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'app/ongkirin_app.dart';
import 'core/config/supabase_config.dart';
import 'core/widgets/brand_logo.dart';
import 'data/models/supabase_session.dart';
import 'data/repositories/admin_read_repository.dart';
import 'data/repositories/seller_repository.dart';
import 'features/account/seller_screen.dart';
import 'features/admin/presentation/admin_local_workspace.dart';
import 'features/admin/presentation/admin_preview_widgets.dart';
import 'features/admin/presentation/admin_tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const rawOrigin = String.fromEnvironment('ONGKIRIN_ADMIN_LOCAL_URL');
  const key = String.fromEnvironment('ONGKIRIN_ADMIN_LOCAL_PUBLISHABLE_KEY');
  final origin = Uri.tryParse(rawOrigin);
  final applicant = Uri.base.queryParameters['seller'] == '1';
  if (Uri.base.queryParameters['shop'] == '1') {
    // The consumer app uses its own REST sign-in and secure session storage.
    // Do not start the review operator or subscribe to its auth broadcasts.
    if (SupabaseConfig.localShop &&
        Uri.base.origin == 'http://127.0.0.1:5194' &&
        rawOrigin == SupabaseConfig.projectUrl &&
        key == SupabaseConfig.publishableKey &&
        SupabaseConfig.isConfigured) {
      runApp(const OngkirinApp());
    } else {
      runApp(
        const MaterialApp(
          home: Scaffold(body: Center(child: Text('Toko belum tersedia.'))),
        ),
      );
    }
    return;
  }
  final ready =
      Uri.base.scheme == 'http' &&
      Uri.base.host == '127.0.0.1' &&
      origin != null &&
      AdminReadRepository.supportsLocalConfig(origin, key) &&
      (!applicant ||
          (SellerRepository.featureEnabled &&
              const bool.fromEnvironment('ONGKIRIN_ADMIN_REVIEW') &&
              Uri.base.origin == 'http://127.0.0.1:5194' &&
              origin.origin == SellerRepository.localOrigin));

  runApp(
    MaterialApp(
      title: applicant ? 'Ongkirin Seller' : 'Ongkirin Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: ready
          ? applicant
                ? const _LocalApplicant()
                : _LocalReview(origin: origin, publishableKey: key)
          : const Scaffold(
              body: Center(child: Text('Ruang kerja belum tersedia.')),
            ),
    ),
  );
}

// GoTrue on web synchronizes sessions across tabs for a host. The applicant
// tab must never subscribe to the operator's auth channel or post to it.
class _LocalApplicant extends StatefulWidget {
  const _LocalApplicant();

  @override
  State<_LocalApplicant> createState() => _LocalApplicantState();
}

class _LocalApplicantState extends State<_LocalApplicant> {
  final _http = http.Client();
  late Future<SellerRepository> _login = _open();

  Future<SellerRepository> _open() async {
    final response = await _http
        .post(
          Uri.base.resolve('/__review/applicant'),
          headers: const {'X-Ongkirin-Review': '1'},
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200 || response.body.isEmpty) {
      throw SellerFailure.session;
    }
    final session = SupabaseSession.fromStored(accessToken: response.body);
    if (session.isExpired || session.userId == null) {
      throw SellerFailure.session;
    }
    return SellerRepository(
      client: _http,
      readSession: () => session,
      origin: SellerRepository.localOrigin,
      enabled: true,
    );
  }

  @override
  void dispose() {
    _http.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SellerRepository>(
    future: _login,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return SellerScreen(repository: snapshot.requireData);
      }
      return Scaffold(
        body: Center(
          child: snapshot.hasError
              ? OutlinedButton(
                  onPressed: () => setState(() => _login = _open()),
                  child: const Text('Coba masuk kembali'),
                )
              : const CircularProgressIndicator(),
        ),
      );
    },
  );
}

class _LocalReview extends StatefulWidget {
  const _LocalReview({required this.origin, required this.publishableKey});

  final Uri origin;
  final String publishableKey;

  @override
  State<_LocalReview> createState() => _LocalReviewState();
}

class _LocalReviewState extends State<_LocalReview> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final SupabaseClient _authClient;
  late final http.Client _http;
  late final AdminReadRepository _repository;
  SellerRepository? _sellers;
  late final StreamSubscription<AuthState> _authChanges;
  Set<String> _capabilities = const {};
  bool _admitted = false;
  bool _busy = false;
  String? _error;

  bool get _demo =>
      const bool.fromEnvironment('ONGKIRIN_ADMIN_REVIEW') &&
      Uri.base.origin == 'http://127.0.0.1:5194' &&
      widget.origin.origin == 'http://127.0.0.1:56821';

  SupabaseSession? _session() {
    final session = _authClient.auth.currentSession;
    if (session == null) return null;
    return SupabaseSession.fromStored(
      accessToken: session.accessToken,
      userId: session.user.id,
    );
  }

  @override
  void initState() {
    super.initState();
    _authClient = SupabaseClient(widget.origin.origin, widget.publishableKey);
    _http = http.Client();
    _repository = AdminReadRepository(
      client: _http,
      origin: widget.origin,
      publishableKey: widget.publishableKey,
      enabled: true,
      readSession: _session,
    );
    _authChanges = _authClient.auth.onAuthStateChange.listen(
      (event) {
        if (mounted && _admitted && event.session == null) {
          setState(() {
            _admitted = false;
            _error = 'Sesi Admin telah berakhir.';
          });
        }
      },
      onError: (Object _) {
        if (!mounted) return;
        setState(() {
          _admitted = false;
          _error = 'Sesi Admin tidak dapat diperbarui.';
        });
      },
    );
    if (_demo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_signIn());
      });
    }
  }

  @override
  void dispose() {
    unawaited(_authChanges.cancel());
    unawaited(_authClient.dispose());
    _http.close();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _clearSession() async {
    try {
      if (_authClient.auth.currentSession != null) {
        await _authClient.auth.signOut(scope: SignOutScope.local);
      }
    } on AuthException {
      // An unavailable Auth service must not restore a hidden Admin workspace.
    }
  }

  Future<void> _signIn() async {
    if (_busy) return;
    final email = _email.text.trim();
    final password = _password.text;
    if (!_demo && (email.isEmpty || password.isEmpty)) {
      setState(() => _error = 'Isi email dan kata sandi akun operator.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_demo) {
        final response = await _http
            .post(
              Uri.base.resolve('/__review/session'),
              headers: const {'X-Ongkirin-Review': '1'},
            )
            .timeout(const Duration(seconds: 12));
        if (response.statusCode != 200 || response.body.isEmpty) {
          throw AdminReadFailure.unavailable;
        }
        final issued = await _authClient.auth.setSession(response.body);
        if (issued.session == null) throw AdminReadFailure.authRequired;
      } else {
        await _authClient.auth.signInWithPassword(
          email: email,
          password: password,
        );
      }
      _capabilities = (await _repository.fetchCapabilities()).data;
      if (_authClient.auth.currentSession == null) {
        throw AdminReadFailure.authRequired;
      }
      if (_demo && SellerRepository.featureEnabled) {
        _sellers = SellerRepository(
          client: _http,
          readSession: _session,
          origin: widget.origin.origin,
          enabled: true,
        );
      }
    } on AdminReadFailure catch (error) {
      return _rejectLogin(switch (error) {
        AdminReadFailure.forbidden =>
          'Akses ditolak. Akun ini tidak memiliki akses Admin.',
        AdminReadFailure.authRequired =>
          'Sesi berakhir. Masuk ulang untuk melanjutkan.',
        AdminReadFailure.invalidResponse =>
          'Respons Admin tidak sesuai kontrak.',
        _ => 'Akses Admin belum dapat diverifikasi.',
      });
    } on AuthException {
      return _rejectLogin('Login gagal. Coba masuk kembali.');
    } catch (_) {
      return _rejectLogin('Layanan akun belum dapat dihubungi.');
    }
    if (!mounted) return;
    _password.clear();
    setState(() {
      _admitted = true;
      _busy = false;
    });
  }

  Future<void> _rejectLogin(String failure) async {
    await _clearSession();
    if (!mounted) return;
    _password.clear();
    setState(() {
      _admitted = false;
      _busy = false;
      _error = failure;
    });
  }

  Future<void> _signOut() async {
    setState(() {
      _admitted = false;
      _busy = true;
      _error = null;
    });
    await _clearSession();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_admitted) {
      return AdminLocalWorkspace(
        repository: _repository,
        sellers: _sellers,
        onSignOut: _signOut,
        capabilities: _capabilities,
      );
    }

    return Scaffold(
      backgroundColor: AdminTokens.canvas,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: AdminCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BrandLogo(
                      variant: BrandLogoVariant.horizontal,
                      width: 152,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Masuk Admin',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _demo
                        ? 'Masuk untuk melihat pesanan, persediaan, dan kinerja toko.'
                        : 'Gunakan akun operator untuk mengelola toko.',
                  ),
                  if (!_demo) ...[
                    const SizedBox(height: 20),
                    TextField(
                      controller: _email,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Email operator',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: true,
                      onSubmitted: (_) => _signIn(),
                      decoration: const InputDecoration(
                        labelText: 'Kata sandi',
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _signIn,
                    child: Text(
                      _busy
                          ? 'Memverifikasi…'
                          : _demo
                          ? 'Masuk ke ruang kerja'
                          : 'Masuk',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
