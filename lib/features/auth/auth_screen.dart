import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/services/supabase_rest_service.dart';

class AuthScreen extends StatefulWidget {
  final SupabaseRestService service;

  const AuthScreen({super.key, required this.service});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _registerMode = false;
  bool _loading = false;
  String? _message;

  SupabaseRestService get service => widget.service;

  @override
  void initState() {
    super.initState();
    service.restoreSession().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      if (_registerMode) {
        await service.register(
          fullName: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
        );
        _message = 'Akun berhasil dibuat. Silakan cek email jika verifikasi diminta.';
      } else {
        await service.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
        _message = 'Login berhasil.';
      }
    } on SupabaseRestException catch (error) {
      _message = error.message;
    } catch (_) {
      _message = 'Koneksi ke Supabase gagal. Periksa internet dan konfigurasi aplikasi.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signOut() async {
    await service.signOut();
    if (mounted) setState(() {});
  }

  Future<void> _signInWithGoogle() async {
    final current = Uri.base;
    if (current.scheme.isEmpty || current.host.isEmpty) {
      setState(() {
        _message = 'Google login untuk Web membutuhkan alamat aplikasi yang valid.';
      });
      return;
    }
    final redirectTo = current.replace(fragment: '', query: '').toString();
    final launched = await launchUrl(
      service.googleAuthUri(redirectTo: redirectTo),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      setState(() => _message = 'Halaman Google tidak dapat dibuka.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = service.session;
    return Scaffold(
      appBar: AppBar(title: const Text('Akun Ongkirin')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            const Icon(Icons.account_circle_rounded, size: 64, color: Color(0xFF0F766E)),
            const SizedBox(height: 12),
            Text(
              session == null ? 'Masuk ke Ongkirin' : 'Akun sudah terhubung',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              session == null
                  ? 'Simpan keranjang, alamat, dan riwayat pembelian di satu akun.'
                  : session.email ?? 'Sesi Supabase aktif',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 24),
            if (session != null)
              FilledButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Keluar'),
              )
            else ...[
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _signInWithGoogle,
                  icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                  label: const Text('Lanjutkan dengan Google'),
                ),
              ),
              const SizedBox(height: 18),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('atau'),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 18),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    if (_registerMode) ...[
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nama lengkap',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (value) => value == null || value.trim().isEmpty
                            ? 'Nama belum diisi.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: (value) => value == null || !value.contains('@')
                          ? 'Masukkan email yang valid.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline_rounded),
                      ),
                      validator: (value) => value == null || value.length < 6
                          ? 'Password minimal 6 karakter.'
                          : null,
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _loading ? null : _submit,
                        child: _loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(_registerMode ? 'Buat akun' : 'Masuk'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _loading
                    ? null
                    : () => setState(() {
                        _registerMode = !_registerMode;
                        _message = null;
                      }),
                child: Text(
                  _registerMode
                      ? 'Sudah punya akun? Masuk'
                      : 'Belum punya akun? Daftar',
                ),
              ),
            ],
            if (_message != null) ...[
              const SizedBox(height: 16),
              Text(
                _message!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF0F766E)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
