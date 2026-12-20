import 'dart:collection';

import 'asset_slot.dart';

class ApprovedAssetRecord {
  final String id;
  final String path;
  final String sha256;
  final String reviewer;
  final String approvedAt;
  final String sourceRef;
  final String licenseOrRights;

  const ApprovedAssetRecord({
    required this.id,
    required this.path,
    required this.sha256,
    required this.reviewer,
    required this.approvedAt,
    required this.sourceRef,
    required this.licenseOrRights,
  });
}

class ApprovedAssetManifest {
  final UnmodifiableMapView<String, ApprovedAssetRecord> records;

  ApprovedAssetManifest._(Map<String, ApprovedAssetRecord> records)
    : records = UnmodifiableMapView(records);

  factory ApprovedAssetManifest.empty() => ApprovedAssetManifest._({});

  factory ApprovedAssetManifest.fromJson(Map<String, dynamic> json) {
    if (json['schema_version'] != 1 || json['assets'] is! List) {
      throw const FormatException('Manifest aset tidak memiliki schema E9.');
    }
    final records = <String, ApprovedAssetRecord>{};
    for (final raw in json['assets'] as List) {
      if (raw is! Map) {
        throw const FormatException('Entry manifest aset tidak valid.');
      }
      final entry = Map<String, dynamic>.from(raw);
      final id = _requiredString(entry, 'id');
      if (!AssetSlotIds.known.contains(id)) {
        throw FormatException('Slot aset tidak dikenal: $id');
      }
      if (records.containsKey(id)) {
        throw FormatException('Slot aset duplikat: $id');
      }
      final path = _requiredString(entry, 'path');
      _validatePortablePath(path);
      final hash = _requiredString(entry, 'sha256').toLowerCase();
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)) {
        throw FormatException('SHA256 aset tidak valid: $id');
      }
      final approval = entry['approval'];
      if (approval is! Map) {
        throw FormatException('Approval aset belum lengkap: $id');
      }
      final approvalMap = Map<String, dynamic>.from(approval);
      final approvedAt = _requiredString(approvalMap, 'approved_at');
      if (DateTime.tryParse(approvedAt) == null) {
        throw FormatException('Tanggal approval aset tidak valid: $id');
      }
      records[id] = ApprovedAssetRecord(
        id: id,
        path: path,
        sha256: hash,
        reviewer: _requiredString(approvalMap, 'reviewer'),
        approvedAt: approvedAt,
        sourceRef: _requiredString(approvalMap, 'source_ref'),
        licenseOrRights: _requiredString(entry, 'license_or_rights'),
      );
    }
    return ApprovedAssetManifest._(records);
  }

  ApprovedAssetRecord? operator [](String slotId) => records[slotId];

  static String _requiredString(Map<String, dynamic> source, String key) {
    final value = source[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Field $key wajib diisi.');
    }
    return value.trim();
  }

  static void _validatePortablePath(String path) {
    if (path.contains('\\') ||
        path.contains(':') ||
        path.contains('\u0000') ||
        path.startsWith('/') ||
        path
            .split('/')
            .any((part) => part.isEmpty || part == '.' || part == '..')) {
      throw const FormatException(
        'Path aset tidak portable atau keluar scope.',
      );
    }
  }
}

class AssetResolver {
  final ApprovedAssetManifest manifest;

  const AssetResolver(this.manifest);

  String? localAssetPath(String slotId) {
    final record = manifest[slotId];
    if (record == null || !record.path.startsWith('assets/')) return null;
    return record.path;
  }

  bool hasLocalAsset(String slotId) => localAssetPath(slotId) != null;
}

final defaultAssetResolver = AssetResolver(ApprovedAssetManifest.empty());
