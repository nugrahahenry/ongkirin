import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/ongkirin_refresh.dart';
import '../../data/repositories/seller_repository.dart';

class SellerScreen extends StatefulWidget {
  const SellerScreen({super.key, required this.repository});
  final SellerRepository repository;
  @override
  State<SellerScreen> createState() => _SellerScreenState();
}

class _SellerScreenState extends State<SellerScreen>
    with WidgetsBindingObserver {
  SellerStatus? _status;
  SellerBusiness? _business;
  SellerVolume? _volume;
  bool _confirmed = false;
  bool _busy = false;
  SellerFailure? _error;
  Timer? _check;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _check?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _status?.state == SellerState.pending) {
      _load();
    }
  }

  Future<void> _load({bool submit = false}) async {
    if (_busy) return;
    _check?.cancel();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = submit
          ? await widget.repository.apply(
              _business!,
              _volume!,
              previousId: _status?.id,
              confirmed: _confirmed,
            )
          : await widget.repository.status();
      if (!mounted) return;
      setState(() {
        _status = result;
        if (submit) {
          _business = null;
          _volume = null;
          _confirmed = false;
        }
      });
      if (result.state == SellerState.pending) {
        _check = Timer(const Duration(seconds: 12), () {
          if (mounted &&
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed &&
              ModalRoute.of(context)?.isCurrent == true) {
            _load();
          }
        });
      }
    } on SellerFailure catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _status = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final status = _status;
    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: AppBar(
        title: const Text('Akun seller'),
        actions: [
          AnimatedRefreshIconButton(
            onPressed: _busy ? null : _load,
            spinning: _busy,
            tooltip: 'Perbarui status',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Text(_error!.message, style: theme.bodyLarge),
                  const SizedBox(height: 16),
                  AnimatedRefreshButton(onPressed: _load, label: 'Muat ulang'),
                ] else if (status == null)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  _summary(status),
                  if (status.state == SellerState.pending) ...[
                    const SizedBox(height: 16),
                    AnimatedRefreshButton(
                      onPressed: _busy ? null : _load,
                      icon: Icons.sync_rounded,
                      spinning: _busy,
                      label: 'Cek status',
                    ),
                  ] else if (status.state != SellerState.active) ...[
                    const SizedBox(height: 24),
                    Text('Jenis usaha', style: theme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final option in SellerBusiness.values)
                          ChoiceChip(
                            label: Text(option.label),
                            selected: _business == option,
                            onSelected: _busy
                                ? null
                                : (_) => setState(() => _business = option),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text('Pengiriman per bulan', style: theme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final option in SellerVolume.values)
                          ChoiceChip(
                            label: Text(option.label),
                            selected: _volume == option,
                            onSelected: _busy
                                ? null
                                : (_) => setState(() => _volume = option),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'Data usaha saya benar. Saya setuju admin meninjau pengajuan ini dan menggunakan status seller untuk statistik pembelian ulang.',
                      ),
                      value: _confirmed,
                      onChanged: _busy
                          ? null
                          : (value) =>
                                setState(() => _confirmed = value == true),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed:
                          _busy ||
                              !_confirmed ||
                              _business == null ||
                              _volume == null
                          ? null
                          : () => _load(submit: true),
                      child: Text(
                        _busy
                            ? 'Mengirim…'
                            : status.state == SellerState.none
                            ? 'Kirim pengajuan'
                            : 'Ajukan kembali',
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summary(SellerStatus status) {
    final (icon, title, message) = switch (status.state) {
      SellerState.none => (
        Icons.storefront_outlined,
        'Daftar sebagai seller',
        'Pilih jenis usaha dan perkiraan jumlah paket yang kamu kirim. Admin akan meninjau pengajuanmu.',
      ),
      SellerState.pending => (
        Icons.hourglass_top_rounded,
        'Menunggu verifikasi',
        'Pengajuan sudah diterima. Status akan diperbarui setelah admin meninjau data usahamu.',
      ),
      SellerState.rejected => (
        Icons.info_outline,
        'Pengajuan belum disetujui',
        '${status.rejection!.label}. Periksa data sebelum mengajukan kembali.',
      ),
      SellerState.inactive => (
        Icons.pause_circle_outline,
        'Status seller tidak aktif',
        'Ajukan kembali jika usahamu sudah memenuhi syarat.',
      ),
      SellerState.active => (
        Icons.verified_rounded,
        'Seller terverifikasi',
        'Akunmu telah disetujui. Status seller berlaku untuk pembelian berikutnya.',
      ),
    };
    final warning =
        status.state == SellerState.rejected ||
        status.state == SellerState.inactive;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: warning ? AppColors.warningSurface : AppColors.mint,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 36,
                color: warning ? AppColors.warning : AppColors.teal700,
              ),
              const SizedBox(height: 14),
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(message),
              if (status.id != null && status.state != SellerState.active) ...[
                const SizedBox(height: 14),
                Text(
                  'Pengajuan #${status.id!.substring(0, 8).toUpperCase()}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
