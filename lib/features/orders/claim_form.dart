import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/after_sales.dart';
import 'claim_photo_stub.dart' if (dart.library.html) 'claim_photo_web.dart';

typedef PhotoPicker = Future<Uint8List?> Function();

Future<ClaimEvidence?> showClaimForm(
  BuildContext context, {
  required String invoice,
  required bool cancellation,
  bool received = false,
  PhotoPicker? picker,
}) => Navigator.of(context).push<ClaimEvidence>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _ClaimForm(
      invoice: invoice,
      cancellation: cancellation,
      received: received,
      picker: picker ?? pickClaimPhoto,
    ),
  ),
);

class _ClaimForm extends StatefulWidget {
  const _ClaimForm({
    required this.invoice,
    required this.cancellation,
    required this.received,
    required this.picker,
  });
  final String invoice;
  final bool cancellation, received;
  final PhotoPicker picker;
  @override
  State<_ClaimForm> createState() => _ClaimFormState();
}

class _ClaimFormState extends State<_ClaimForm> {
  String? _reason;
  String _text = '';
  Uint8List? _photo;
  bool _picking = false;
  bool _failed = false;

  Future<void> _pick() async {
    setState(() {
      _picking = true;
      _failed = false;
    });
    try {
      final bytes = await widget.picker();
      if (!mounted || bytes == null) return;
      _photo = bytes;
    } catch (_) {
      _failed = true;
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final choices = widget.cancellation
        ? cancellationReasons
        : complaintReasons;
    final count = ClaimEvidence.words(_text);
    final sensitive = ClaimEvidence.sensitive(_text);
    final valid =
        !_picking &&
        _reason != null &&
        !sensitive &&
        count >= 10 &&
        _photo != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.cancellation ? 'Pembatalan' : 'Komplain'),
        leading: BackButton(onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.invoice,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Apa kendalanya?',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  for (final item in choices.entries)
                    if (!(widget.received && item.key == 'missing_package'))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: _reason == item.key
                              ? AppColors.mint
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          child: ListTile(
                            selected: _reason == item.key,
                            onTap: () => setState(() => _reason = item.key),
                            title: Text(item.value),
                            trailing: Icon(
                              _reason == item.key
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 12),
                  TextField(
                    minLines: 4,
                    maxLines: 8,
                    maxLength: 800,
                    keyboardType: TextInputType.multiline,
                    onChanged: (value) => setState(() => _text = value.trim()),
                    decoration: InputDecoration(
                      labelText: 'Keterangan',
                      alignLabelWithHint: true,
                      hintText:
                          'Ceritakan masalah, waktu kejadian, dan bagian yang perlu kami periksa.',
                      errorText: sensitive
                          ? 'Hapus tautan dan informasi kontak.'
                          : null,
                      errorMaxLines: 3,
                      counterText: '$count kata · minimal 10',
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Foto bukti',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    widget.cancellation || _reason == 'missing_package'
                        ? 'Gunakan tangkapan layar yang menjelaskan kendala. Tutupi nama, alamat, resi, dan data pembayaran.'
                        : 'Tampilkan bagian yang bermasalah. Tutupi wajah, alamat, dan nomor telepon.',
                  ),
                  if (_photo != null) EvidenceImage(_photo!),
                  if (_failed)
                    const Text(
                      'Foto gagal diproses. Gunakan JPG atau PNG hingga 4 MB.',
                      style: TextStyle(color: AppColors.warning),
                    ),
                  OutlinedButton.icon(
                    onPressed: _picking ? null : _pick,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(
                      _picking
                          ? 'Memproses foto…'
                          : _photo == null
                          ? 'Pilih foto'
                          : 'Ganti foto',
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Jika disetujui, seluruh tagihan termasuk ongkir masuk ke Saldo Ongkirin. Saldo hanya untuk belanja dan tidak bisa dicairkan.',
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: valid
                        ? () => Navigator.pop(
                            context,
                            ClaimEvidence(_reason!, _text, _photo!),
                          )
                        : null,
                    child: Text(
                      widget.cancellation ? 'Ya, ajukan' : 'Kirim komplain',
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Kembali'),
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

class EvidenceImage extends StatefulWidget {
  const EvidenceImage(this.bytes, {super.key});
  final Uint8List bytes;
  @override
  State<EvidenceImage> createState() => _EvidenceImageState();
}

class _EvidenceImageState extends State<EvidenceImage> {
  late MemoryImage _image = MemoryImage(widget.bytes);
  @override
  void didUpdateWidget(EvidenceImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bytes != oldWidget.bytes) {
      _image.evict();
      _image = MemoryImage(widget.bytes);
    }
  }

  @override
  void dispose() {
    _image.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: InteractiveViewer(
      maxScale: 5,
      child: Image(
        image: _image,
        height: 220,
        fit: BoxFit.contain,
        semanticLabel: 'Foto bukti pengajuan',
        errorBuilder: (_, _, _) => const Text('Foto tidak dapat dibuka.'),
      ),
    ),
  );
}

class EvidenceView extends StatelessWidget {
  const EvidenceView(this.evidence, {super.key});
  final ClaimEvidence evidence;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        caseLabels[evidence.reason] ?? 'Keterangan pembeli',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      Text(evidence.description),
      EvidenceImage(evidence.photo),
    ],
  );
}
