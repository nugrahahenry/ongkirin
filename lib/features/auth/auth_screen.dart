import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/feedback/ongkirin_feedback.dart';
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
  final _confirmPasswordController = TextEditingController();
  bool _registerMode = false;
  bool _loading = false;
  bool _passwordVisible = false;
  bool _confirmPasswordVisible = false;
  String? _message;
  OngkirinFeedbackTone _messageTone = OngkirinFeedbackTone.info;
  StreamSubscription? _sessionSubscription;

  SupabaseRestService get service => widget.service;

  @override
  void initState() {
    super.initState();
    _sessionSubscription = service.sessionChanges.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _sessionSubscription?.cancel();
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
        _message =
            'Akun berhasil dibuat. Silakan cek email jika verifikasi diminta.';
        _messageTone = OngkirinFeedbackTone.success;
      } else {
        await service.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
        _message = 'Login berhasil.';
        _messageTone = OngkirinFeedbackTone.success;
      }
      if (mounted) OngkirinFeedback.showSuccess(context, _message!);
    } on SupabaseRestException catch (error) {
      _message = error.message;
      _messageTone = OngkirinFeedbackTone.error;
      if (mounted) OngkirinFeedback.showError(context, error.message);
    } catch (_) {
      _message =
          'Koneksi ke Supabase gagal. Periksa internet dan konfigurasi aplikasi.';
      _messageTone = OngkirinFeedbackTone.error;
      if (mounted) OngkirinFeedback.showError(context, _message!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signOut() async {
    await service.signOut();
    if (mounted) setState(() {});
  }

  Future<void> _signInWithGoogle() async {
    if (!service.usesSdkAuth) {
      setState(() {
        _message = 'Login Google belum dikonfigurasi untuk aplikasi ini.';
        _messageTone = OngkirinFeedbackTone.info;
      });
      return;
    }
    final redirectUri = SupabaseConfig.configuredAuthRedirect;
    if (redirectUri == null) {
      setState(() {
        _message =
            'Google login belum diaktifkan. Konfigurasikan redirect URL yang disetujui.';
        _messageTone = OngkirinFeedbackTone.info;
      });
      return;
    }
    final redirectTo = redirectUri.toString();
    try {
      final launched = await service.signInWithGoogle(redirectTo: redirectTo);
      if (!launched && mounted) {
        setState(() {
          _message = 'Halaman Google tidak dapat dibuka.';
          _messageTone = OngkirinFeedbackTone.error;
        });
        OngkirinFeedback.showError(context, _message!);
      }
    } on SupabaseRestException catch (error) {
      if (mounted) {
        setState(() {
          _message = error.message;
          _messageTone = OngkirinFeedbackTone.error;
        });
        OngkirinFeedback.showError(context, error.message);
      }
    }
  }

  Future<void> _requestPasswordReset() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _message = 'Masukkan email akun terlebih dahulu.';
        _messageTone = OngkirinFeedbackTone.info;
      });
      return;
    }
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      await service.requestPasswordReset(
        email: email,
        redirectTo: SupabaseConfig.configuredAuthRedirect?.toString(),
      );
      _message = 'Jika akun tersedia, instruksi reset password akan dikirim.';
      _messageTone = OngkirinFeedbackTone.info;
      if (mounted) OngkirinFeedback.showInfo(context, _message!);
    } on SupabaseRestException catch (error) {
      _message = error.message;
      _messageTone = OngkirinFeedbackTone.error;
      if (mounted) OngkirinFeedback.showError(context, error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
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
            const Icon(
              Icons.account_circle_rounded,
              size: 64,
              color: Color(0xFF0F766E),
            ),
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
                  onPressed: _loading || !service.usesSdkAuth
                      ? null
                      : _signInWithGoogle,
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
                        validator: (value) {
                          final name = value?.trim() ?? '';
                          if (name.isEmpty) return 'Nama belum diisi.';
                          if (name.length > 100) {
                            return 'Nama maksimal 100 karakter.';
                          }
                          return null;
                        },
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
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        return email.contains('@')
                            ? null
                            : 'Masukkan email yang valid.';
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_passwordVisible,
                      decoration:
                          const InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(Icons.lock_outline_rounded),
                          ).copyWith(
                            suffixIcon: IconButton(
                              tooltip: _passwordVisible
                                  ? 'Sembunyikan password'
                                  : 'Tampilkan password',
                              onPressed: () => setState(
                                () => _passwordVisible = !_passwordVisible,
                              ),
                              icon: Icon(
                                _passwordVisible
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                      validator: (value) => value == null || value.length < 6
                          ? 'Password minimal 6 karakter.'
                          : null,
                    ),
                    if (_registerMode) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: !_confirmPasswordVisible,
                        decoration: InputDecoration(
                          labelText: 'Konfirmasi password',
                          prefixIcon: const Icon(Icons.lock_reset_outlined),
                          suffixIcon: IconButton(
                            tooltip: _confirmPasswordVisible
                                ? 'Sembunyikan password'
                                : 'Tampilkan password',
                            onPressed: () => setState(
                              () => _confirmPasswordVisible =
                                  !_confirmPasswordVisible,
                            ),
                            icon: Icon(
                              _confirmPasswordVisible
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        validator: (value) => value != _passwordController.text
                            ? 'Konfirmasi password tidak sama.'
                            : null,
                      ),
                    ],
                    if (!_registerMode)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _loading ? null : _requestPasswordReset,
                          child: const Text('Lupa password?'),
                        ),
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
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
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
                        _messageTone = OngkirinFeedbackTone.info;
                      }),
                child: Text(
                  _registerMode
                      ? 'Sudah punya akun? Masuk'
                      : 'Belum punya akun? Daftar',
                ),
              ),
            ],
            const SizedBox(height: 16),
            OngkirinAnimatedFeedback(message: _message, tone: _messageTone),
          ],
        ),
      ),
    );
  }
}
