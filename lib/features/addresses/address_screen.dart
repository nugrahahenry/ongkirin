import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../data/models/address_draft.dart';
import '../../data/models/location_reference.dart';
import '../../data/models/user_address.dart';
import '../calculator/calculator_controller.dart';
import '../location_search/location_search_sheet.dart';
import 'address_controller.dart';

class AddressScreen extends StatefulWidget {
  final AddressController controller;
  final CalculatorController calculatorController;

  const AddressScreen({
    super.key,
    required this.controller,
    required this.calculatorController,
  });

  @override
  State<AddressScreen> createState() => _AddressScreenState();
}

class _AddressScreenState extends State<AddressScreen> {
  @override
  void initState() {
    super.initState();
    if (SupabaseConfig.e7AddressesEnabled) widget.controller.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return Scaffold(
          appBar: OngkirinHeader(
            title: 'Alamat Saya',
            subtitle: 'Kelola tujuan pengiriman tersimpan',
            leadingIcon: Icons.location_on_rounded,
            light: true,
            backgroundAsset:
                'assets/brand/motifs/brand-bg-header-wave-mint.png',
            onBack: () => Navigator.of(context).pop(),
            actions: [
              if (SupabaseConfig.e7AddressesEnabled)
                IconButton(
                  tooltip: 'Tambah alamat',
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add_location_alt_outlined),
                ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          body: SafeArea(child: _buildBody()),
        );
      },
    );
  }

  Widget _buildBody() {
    if (!SupabaseConfig.e7AddressesEnabled) {
      return ListView(
        padding: EdgeInsets.all(AppSpacing.lg),
        children: [
          FeatureUnavailablePanel(
            title: 'Alamat belum diaktifkan',
            message:
                'Pengelolaan alamat sedang disiapkan dan akan tersedia setelah layanan akun terhubung.',
          ),
        ],
      );
    }
    if (widget.controller.isLoading && widget.controller.addresses.isEmpty) {
      return const OngkirinAddressListSkeleton();
    }
    if (widget.controller.errorMessage != null &&
        widget.controller.addresses.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          EmptyState(
            title: 'Alamat belum dapat dimuat',
            message: widget.controller.errorMessage!,
            icon: Icons.location_off_outlined,
            onAction: widget.controller.load,
            actionLabel: 'Coba lagi',
          ),
        ],
      );
    }
    if (widget.controller.addresses.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          EmptyState(
            title: 'Belum ada alamat',
            message:
                'Tambahkan alamat penerima agar tujuan pengiriman bisa dipilih saat checkout.',
            icon: Icons.location_on_outlined,
            onAction: _openForm,
            actionLabel: 'Tambah alamat',
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: widget.controller.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: widget.controller.addresses.map(_buildAddressCard).toList(),
      ),
    );
  }

  Widget _buildAddressCard(UserAddress address) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(
          color: address.isDefault
              ? AppColors.teal700.withAlpha(90)
              : const Color(0xFFE2ECE8),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.teal700,
                  size: 19,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Text(
                  address.label,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (address.isDefault)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFC8E7DC)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 14,
                        color: AppColors.teal700,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Default',
                        style: TextStyle(
                          color: AppColors.teal700,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Text(
            address.recipientName,
            style: const TextStyle(
              color: AppColors.navy900,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            address.phone,
            style: const TextStyle(color: AppColors.slate500),
          ),
          const SizedBox(height: 4),
          Text(
            [
                  address.addressLine,
                  address.district,
                  address.city,
                  address.province,
                ]
                .whereType<String>()
                .where((value) => value.trim().isNotEmpty)
                .join(', '),
            style: const TextStyle(color: AppColors.slate500, height: 1.4),
          ),
          if (address.rajaOngkirLocationId == null ||
              address.rajaOngkirLocationId! <= 0) ...[
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Wilayah perlu diperbarui sebelum alamat dapat dipakai checkout.',
              style: TextStyle(
                color: AppColors.warning,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => _openForm(address),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
              TextButton.icon(
                onPressed: address.isDefault
                    ? null
                    : () => widget.controller.setDefault(address.id),
                icon: const Icon(Icons.star_outline_rounded),
                label: const Text('Jadikan default'),
              ),
              IconButton(
                tooltip: 'Hapus alamat',
                onPressed: () => _delete(address),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openForm([UserAddress? address]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddressFormScreen(
          controller: widget.controller,
          calculatorController: widget.calculatorController,
          initial: address,
        ),
      ),
    );
  }

  Future<void> _delete(UserAddress address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus alamat?'),
        content: const Text(
          'Alamat akan dihapus dari akun aktif setelah konfirmasi server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.controller.delete(address.id);
  }
}

class AddressFormScreen extends StatefulWidget {
  final AddressController controller;
  final CalculatorController calculatorController;
  final UserAddress? initial;

  const AddressFormScreen({
    super.key,
    required this.controller,
    required this.calculatorController,
    this.initial,
  });

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  late final TextEditingController _label;
  late final TextEditingController _recipient;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _district;
  late final TextEditingController _city;
  late final TextEditingController _province;
  late final TextEditingController _postal;
  int? _regionId;
  double? _latitude;
  double? _longitude;
  bool _isDefault = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _label = TextEditingController(text: initial?.label ?? 'Rumah');
    _recipient = TextEditingController(text: initial?.recipientName ?? '');
    _phone = TextEditingController(text: initial?.phone ?? '');
    _address = TextEditingController(text: initial?.addressLine ?? '');
    _district = TextEditingController(text: initial?.district ?? '');
    _city = TextEditingController(text: initial?.city ?? '');
    _province = TextEditingController(text: initial?.province ?? '');
    _postal = TextEditingController(text: initial?.postalCode ?? '');
    _regionId = initial?.rajaOngkirLocationId;
    _latitude = initial?.latitude;
    _longitude = initial?.longitude;
    _isDefault = initial?.isDefault ?? false;
  }

  @override
  void dispose() {
    _label.dispose();
    _recipient.dispose();
    _phone.dispose();
    _address.dispose();
    _district.dispose();
    _city.dispose();
    _province.dispose();
    _postal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: OngkirinHeader(
        title: widget.initial == null ? 'Tambah Alamat' : 'Edit Alamat',
        subtitle: 'Detail penerima & kecamatan tujuan',
        leadingIcon: Icons.edit_location_alt_rounded,
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            const Text(
              'Informasi penerima',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.sm),
            _field(_label, 'Label alamat', icon: Icons.label_outline_rounded),
            _field(
              _recipient,
              'Nama penerima',
              icon: Icons.person_outline_rounded,
            ),
            _field(
              _phone,
              'Nomor telepon',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Wilayah dan detail alamat',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.sm),
            _field(
              _address,
              'Alamat jalan',
              icon: Icons.home_outlined,
              maxLines: 3,
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _pickRegion,
              icon: const Icon(Icons.map_outlined),
              label: Text(
                _regionId == null
                    ? 'Pilih kota / kecamatan'
                    : 'Wilayah terpilih #$_regionId',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _field(_district, 'Kecamatan', icon: Icons.location_city_outlined),
            _field(
              _city,
              'Kota atau kabupaten',
              icon: Icons.apartment_outlined,
            ),
            _field(_province, 'Provinsi', icon: Icons.public_outlined),
            _field(
              _postal,
              'Kode pos (opsional)',
              icon: Icons.markunread_mailbox_outlined,
              keyboardType: TextInputType.number,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Jadikan alamat default'),
              value: _isDefault,
              onChanged: (value) => setState(() => _isDefault = value),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: AppSpacing.md),
            PrimaryAction(
              label: 'Simpan alamat',
              icon: Icons.save_outlined,
              onPressed: widget.controller.isSaving ? null : _save,
              busy: widget.controller.isSaving,
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    IconData? icon,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon == null ? null : Icon(icon, size: 20),
        ),
      ),
    );
  }

  Future<void> _pickRegion() async {
    final apiKey = widget.calculatorController.apiKey?.trim() ?? '';
    if (apiKey.isEmpty && !widget.calculatorController.hasApiKey) {
      setState(() => _error = 'Pencarian wilayah belum terhubung saat ini.');
      return;
    }
    final result = await showModalBottomSheet<LocationReference>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LocationSearchSheet(
        apiKey: apiKey,
        service: widget.calculatorController.service,
        title: 'Pilih region alamat',
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (_regionId != result.id || _postal.text.trim().isEmpty) {
        _postal.text = result.postalCode ?? '';
      }
      _regionId = result.id;
      _district.text = result.districtName ?? result.subdistrictName ?? '';
      _city.text = result.cityName ?? result.name;
      _province.text = result.provinceName ?? result.hierarchyLabel;
      _latitude = null;
      _longitude = null;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (widget.initial == null && _regionId == null) {
      setState(() => _error = 'Pilih kota atau kecamatan untuk alamat baru.');
      return;
    }
    final draft = AddressDraft(
      label: _label.text,
      recipientName: _recipient.text,
      phone: _phone.text,
      addressLine: _address.text,
      district: _district.text,
      city: _city.text,
      province: _province.text,
      postalCode: _postal.text,
      rajaOngkirLocationId: _regionId,
      latitude: _latitude,
      longitude: _longitude,
      isDefault: _isDefault,
    );
    if (!draft.isValid) {
      setState(() => _error = draft.validationErrors.first);
      return;
    }
    final saved = widget.initial == null
        ? await widget.controller.create(draft)
        : await widget.controller.update(widget.initial!.id, draft);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(
        () => _error =
            widget.controller.errorMessage ?? 'Alamat belum dapat disimpan.',
      );
    }
  }
}
