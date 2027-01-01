import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/feedback/ongkirin_feedback.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/validation/content_filter.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/studio_hero_banner.dart';
import '../info/about_ongkirin_screen.dart';
import '../info/info_help_screen.dart';
import '../motion/signature_experience_shell.dart';
import '../../data/models/supabase_session.dart';
import '../../data/services/supabase_rest_service.dart';

class AuthScreen extends StatefulWidget {
  final SupabaseRestService service;
  final VoidCallback? onBack;
  final VoidCallback? onAuthenticated;

  const AuthScreen({
    super.key,
    required this.service,
    this.onBack,
    this.onAuthenticated,
  });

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
    _passwordController.addListener(_onPasswordDraftChanged);
    _sessionSubscription = service.sessionChanges.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _onPasswordDraftChanged() {
    if (_registerMode && mounted) setState(() {});
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordDraftChanged);
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    unawaited(_sessionSubscription?.cancel());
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
        _message = service.isSignedIn
            ? 'Akun berhasil dibuat. Selamat berbelanja!'
            : 'Akun berhasil dibuat. Silakan cek email jika verifikasi diminta.';
        _messageTone = OngkirinFeedbackTone.success;
      } else {
        await service.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
        _message = 'Login berhasil.';
        _messageTone = OngkirinFeedbackTone.success;
      }
      _clearPasswordFields();
      if (mounted && service.isSignedIn) {
        final rawName = _registerMode ? _nameController.text.trim() : '';
        final displayName = rawName.isNotEmpty
            ? rawName.split(RegExp(r'\s+')).first
            : service.session?.email?.split('@').first;
        await showSignatureExperienceDialog(
          context: context,
          kind: SignatureExperienceKind.welcomeAboard,
          displayName: displayName,
        );
      } else if (mounted) {
        OngkirinFeedback.showSuccess(context, _message!);
      }
      if (mounted && service.isSignedIn && widget.onAuthenticated != null) {
        widget.onAuthenticated!();
      }
    } on SupabaseRestException catch (error) {
      final verificationNotice =
          _registerMode &&
          error.message.toLowerCase().startsWith('registrasi berhasil');
      _message = error.message;
      _messageTone = verificationNotice
          ? OngkirinFeedbackTone.info
          : OngkirinFeedbackTone.error;
      if (verificationNotice) {
        _clearPasswordFields();
        if (mounted) OngkirinFeedback.showInfo(context, error.message);
      } else if (mounted) {
        OngkirinFeedback.showError(context, error.message);
      }
    } catch (_) {
      _message =
          'Tidak dapat terhubung ke layanan akun saat ini. Periksa koneksi internetmu lalu coba lagi.';
      _messageTone = OngkirinFeedbackTone.error;
      if (mounted) OngkirinFeedback.showError(context, _message!);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signOut() async {
    await service.signOut();
    if (mounted) {
      setState(() {});
      await showSignatureExperienceDialog(
        context: context,
        kind: SignatureExperienceKind.seeYouAgain,
      );
    }
  }

  void _toggleAuthMode() {
    if (_loading) return;
    _clearPasswordFields();
    _formKey.currentState?.reset();
    setState(() {
      _registerMode = !_registerMode;
      _message = null;
      _messageTone = OngkirinFeedbackTone.info;
    });
  }

  void _clearPasswordFields() {
    _passwordController.clear();
    _confirmPasswordController.clear();
  }

  Future<void> _signInWithGoogle() async {
    if (!service.usesSdkAuth) {
      setState(() {
        _message = 'Masuk dengan Google segera hadir di aplikasi ini.';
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
    try {
      final launched = await service.signInWithGoogle(
        redirectTo: redirectUri.toString(),
      );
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
    final backAction =
        widget.onBack ??
        (Navigator.of(context).canPop()
            ? () => Navigator.of(context).pop()
            : null);
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Akun Ongkirin',
        titleWidget: const OngkirinBrandMark(compact: true),
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: backAction,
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
                104,
              ),
              children: [
                _buildAuthIntro(),
                const SizedBox(height: AppSpacing.md),
                if (session != null)
                  _buildConnectedState(session)
                else
                  _buildAuthForm(),
                const SizedBox(height: AppSpacing.md),
                _buildPublicInfoLinks(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAuthIntro() {
    return StudioHeroBanner(
      key: const ValueKey('auth-studio-hero'),
      eyebrow: _registerMode ? 'Akun Baru' : 'Akun Ongkirin',
      eyebrowIcon: _registerMode
          ? Icons.person_add_alt_1_outlined
          : Icons.login_rounded,
      title: _registerMode ? 'Daftar akun Ongkirin' : 'Masuk ke Ongkirin',
      subtitle: _registerMode
          ? 'Buat akun untuk menyimpan keranjang, alamat, dan riwayat pesanan.'
          : 'Simpan keranjang, alamat, dan riwayat pembelian di satu akun.',
      smallBackgroundAsset:
          'assets/hero_bg01_preview/bg-hero-account-auth-landscape-768.webp',
      largeBackgroundAsset:
          'assets/hero_bg01_preview/bg-hero-account-auth-landscape-1536.webp',
      foregroundAsset: 'assets/hero/rin-auth-branded-512.webp',
      foregroundSemanticLabel: 'Ilustrasi Rin menyambut akun Ongkirin',
      foregroundKey: const ValueKey('rin-auth-artwork'),
      typography: StudioHeroTypography.frostedPlate,
      metaChips: [
        StudioHeroMetaChip(
          icon: _registerMode
              ? Icons.shield_outlined
              : Icons.bookmark_border_rounded,
          label: _registerMode ? 'Data terlindungi' : 'Akses cepat',
        ),
      ],
      contentMinHeightCompact: 148,
      contentMinHeightTablet: 172,
      contentMinHeightDesktop: 184,
      copyWidthFraction: 0.60,
    );
  }

  Widget _buildConnectedState(SupabaseSession session) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Akun sudah terhubung',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            session.email ?? 'Sesi akun aktif',
            style: const TextStyle(color: AppColors.slate500),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthForm() {
    final googleReady =
        service.usesSdkAuth && SupabaseConfig.configuredAuthRedirect != null;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          if (!SupabaseConfig.localShop) ...[
            _buildGoogleButton(googleReady: googleReady),
            const SizedBox(height: AppSpacing.md),
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text(
                    'atau',
                    style: TextStyle(color: AppColors.slate500, fontSize: 12.5),
                  ),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
          ] else ...[
            const Text(
              'Gunakan akun khusus perangkat ini. Hindari memakai kata sandi akun lain.',
              style: TextStyle(color: AppColors.slate500),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AutofillGroup(
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  if (_registerMode) ...[
                    TextFormField(
                      key: const ValueKey('auth-name'),
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nama lengkap',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: ContentFilter.validateDisplayName,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  TextFormField(
                    key: const ValueKey('auth-email'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      final valid = RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      ).hasMatch(email);
                      return valid ? null : 'Masukkan email yang valid.';
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _buildPasswordField(
                    fieldKey: const ValueKey('auth-password'),
                    controller: _passwordController,
                    label: 'Password',
                    visible: _passwordVisible,
                    autofillHints: const [AutofillHints.password],
                    onToggle: () =>
                        setState(() => _passwordVisible = !_passwordVisible),
                    validator: (value) => value == null || value.length < 6
                        ? 'Password minimal 6 karakter.'
                        : null,
                  ),
                  if (_registerMode) ...[
                    const SizedBox(height: AppSpacing.sm + 2),
                    _PasswordStrengthMeter(password: _passwordController.text),
                    const SizedBox(height: AppSpacing.md),
                    _buildPasswordField(
                      fieldKey: const ValueKey('auth-confirm-password'),
                      controller: _confirmPasswordController,
                      label: 'Konfirmasi password',
                      visible: _confirmPasswordVisible,
                      autofillHints: const [AutofillHints.newPassword],
                      onToggle: () => setState(
                        () =>
                            _confirmPasswordVisible = !_confirmPasswordVisible,
                      ),
                      validator: (value) => value != _passwordController.text
                          ? 'Konfirmasi password tidak sama.'
                          : null,
                    ),
                  ],
                  if (!_registerMode && !SupabaseConfig.localShop)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading ? null : _requestPasswordReset,
                        child: const Text('Lupa password?'),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_registerMode ? 'Buat akun' : 'Masuk'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: _toggleAuthMode,
            child: Text(
              _registerMode
                  ? 'Sudah punya akun? Masuk'
                  : 'Belum punya akun? Daftar',
            ),
          ),
          OngkirinAnimatedFeedback(message: _message, tone: _messageTone),
        ],
      ),
    );
  }

  Widget _buildGoogleButton({required bool googleReady}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: 50,
      ),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFD5E1DD), width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        onPressed: _loading ? null : _signInWithGoogle,
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CustomPaint(painter: _GoogleGLogoPainter()),
            ),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'Lanjutkan dengan Google',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.navy900,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPublicInfoLinks() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _AuthInfoLinkTile(
            icon: Icons.help_outline_rounded,
            iconBg: const Color(0xFFE8F6FC),
            iconColor: const Color(0xFF0284C7),
            title: 'Info & Bantuan',
            subtitle: 'Panduan cek ongkir, belanja, dan FAQ',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const InfoHelpScreen()),
            ),
          ),
          const Divider(height: 1, indent: 64),
          _AuthInfoLinkTile(
            icon: Icons.info_outline_rounded,
            iconBg: const Color(0xFFF5ECFF),
            iconColor: const Color(0xFF7C3AED),
            title: 'Tentang Ongkirin',
            subtitle: 'Brand story, karakter, dan lisensi',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AboutOngkirinScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField({
    Key? fieldKey,
    required TextEditingController controller,
    required String label,
    required bool visible,
    required Iterable<String> autofillHints,
    required VoidCallback onToggle,
    required FormFieldValidator<String> validator,
  }) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      obscureText: !visible,
      autofillHints: autofillHints,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          tooltip: visible ? 'Sembunyikan password' : 'Tampilkan password',
          onPressed: onToggle,
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
        ),
      ),
      validator: validator,
    );
  }
}

/// Crisp vector Google "G" mark (red/yellow/green/blue) so the button looks
/// authentic at any DPI without relying on a raster asset or extra package.
class _GoogleGLogoPainter extends CustomPainter {
  const _GoogleGLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w * 0.41;
    final stroke = w * 0.19;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;

    const deg = 3.141592653589793 / 180;

    // Blue right-bottom arc
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -8 * deg, 58 * deg, false, paint);

    // Green bottom arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 48 * deg, 88 * deg, false, paint);

    // Yellow left arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 134 * deg, 92 * deg, false, paint);

    // Red top arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 224 * deg, 94 * deg, false, paint);

    // Blue horizontal crossbar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final barTop = center.dy - stroke * 0.46;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx - w * 0.02,
        barTop,
        radius + stroke * 0.50,
        stroke * 0.94,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PasswordStrengthMeter extends StatelessWidget {
  final String password;

  const _PasswordStrengthMeter({required this.password});

  @override
  Widget build(BuildContext context) {
    final result = PasswordStrengthEvaluator.evaluate(password);
    return Semantics(
      label: 'Kekuatan password: ${result.label}',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm + 4),
        decoration: BoxDecoration(
          color: AppColors.slate50,
          borderRadius: BorderRadius.circular(AppRadii.input),
          border: Border.all(color: const Color(0xFFE2ECE8)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kekuatan password',
                    style: TextStyle(
                      color: AppColors.slate500,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  result.label,
                  style: TextStyle(
                    color: result.score == 0
                        ? AppColors.slate500
                        : result.color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 1; i <= 4; i++) ...[
                  if (i > 1) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= result.score
                            ? result.color
                            : const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                _checkItem('8+ karakter', result.hasMinLength),
                _checkItem('Huruf besar & kecil', result.hasUpperAndLower),
                _checkItem('Angka', result.hasDigit),
                _checkItem('Simbol', result.hasSymbol),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _checkItem(String label, bool met) {
    final color = met ? AppColors.teal700 : AppColors.slate500;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 13.5,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: met ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _AuthInfoLinkTile extends StatefulWidget {
  const _AuthInfoLinkTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_AuthInfoLinkTile> createState() => _AuthInfoLinkTileState();
}

class _AuthInfoLinkTileState extends State<_AuthInfoLinkTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          hoverColor: Colors.transparent,
          splashColor: AppColors.mint.withAlpha(140),
          highlightColor: AppColors.mint.withAlpha(90),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            color: _hovered ? const Color(0xFFF3FAF7) : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                AnimatedScale(
                  scale: _hovered ? 1.08 : 1.0,
                  duration: duration,
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: widget.iconBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: _hovered
                            ? widget.iconColor.withAlpha(90)
                            : Colors.transparent,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(widget.icon, color: widget.iconColor, size: 20),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: duration,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: _hovered
                              ? AppColors.teal700
                              : AppColors.navy900,
                        ),
                        child: Text(widget.title),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedSlide(
                  offset: _hovered ? const Offset(0.18, 0) : Offset.zero,
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: _hovered ? AppColors.teal700 : AppColors.slate500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
