import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/supabase_config.dart';
import '../models/supabase_session.dart';

enum SellerState { none, pending, rejected, active, inactive }

enum SellerBusiness {
  ownBrand('own_brand', 'Merek sendiri'),
  reseller('reseller', 'Reseller'),
  handmade('handmade', 'Kerajinan tangan');

  const SellerBusiness(this.code, this.label);
  final String code;
  final String label;
}

enum SellerVolume {
  small('1–30 paket'),
  medium('31–100 paket'),
  large('Lebih dari 100 paket');

  const SellerVolume(this.label);
  final String label;
}

enum SellerDecision {
  approve(null, 'Setujui'),
  mismatch('data_mismatch', 'Data usaha perlu diperbaiki'),
  ineligible('not_eligible', 'Usaha belum memenuhi syarat');

  const SellerDecision(this.reason, this.label);
  final String? reason;
  final String label;
  String get outcome => this == approve ? 'approved' : 'rejected';
}

enum SellerFailure implements Exception {
  session('Sesi berakhir. Silakan masuk kembali.'),
  denied('Akun ini tidak memiliki akses.'),
  changed('Pengajuan sudah berubah. Muat ulang untuk melihat status terbaru.'),
  unavailable('Belum bisa memastikan status pengajuan. Silakan muat ulang.');

  const SellerFailure(this.message);
  final String message;
}

typedef SellerStatus = ({
  SellerState state,
  String? id,
  SellerDecision? rejection,
});
typedef SellerApplication = ({
  String id,
  SellerBusiness business,
  SellerVolume volume,
  DateTime submittedAt,
});
typedef SellerQueue = ({List<SellerApplication> items, bool hasMore});

/// Bound to one signed-in principal. Never retry a write as the next account.
class SellerRepository {
  SellerRepository({
    required this.client,
    required this.readSession,
    required this.origin,
    required this.enabled,
  }) : _owner = readSession()?.userId;

  static const localOrigin = 'http://127.0.0.1:56821';
  static bool get featureEnabled => SupabaseConfig.hostedBuild
      ? SupabaseConfig.hostedSeller
      : const bool.fromEnvironment('ONGKIRIN_SELLER_LOCAL');
  static bool supportsOrigin(String origin) => SupabaseConfig.hostedBuild
      ? SupabaseConfig.hostedSeller && origin == SupabaseConfig.projectUrl
      : origin == localOrigin;
  final http.Client client;
  final SupabaseSession? Function() readSession;
  final String? _owner;
  final String origin;
  final bool enabled;
  static final _uuid = RegExp(r'^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$');

  Future<T> _request<T>(
    String op,
    Map<String, Object?> fields,
    T Function(Map<String, dynamic>) parse,
  ) async {
    if (!enabled || !supportsOrigin(origin)) throw SellerFailure.denied;
    final session = readSession();
    if (session == null ||
        session.isExpired ||
        session.accessToken.isEmpty ||
        _owner == null ||
        _owner.isEmpty ||
        session.userId != _owner) {
      throw SellerFailure.session;
    }
    try {
      final request =
          http.Request(
              'POST',
              Uri.parse('$origin/functions/v1/seller-applications-v1'),
            )
            ..followRedirects = false
            ..headers.addAll({
              if (SupabaseConfig.hostedSeller) 'apikey': SupabaseConfig.publishableKey,
              'content-type': 'application/json',
              'authorization': 'Bearer ${session.accessToken}',
            })
            ..body = jsonEncode({'operation': op, ...fields});
      const timeout = Duration(seconds: 12);
      final response = await client.send(request).timeout(timeout);
      final raw = await response.stream.bytesToString().timeout(timeout);
      if (readSession()?.userId != _owner) throw SellerFailure.session;
      if (response.statusCode != 200) {
        throw switch (response.statusCode) {
          401 => SellerFailure.session,
          403 => SellerFailure.denied,
          404 || 409 => SellerFailure.changed,
          _ => SellerFailure.unavailable,
        };
      }
      final result = jsonDecode(raw) as Map<String, dynamic>;
      if (result['operation'] != op ||
          result['schema_version'] != 1 ||
          result['scope_label'] != 'isolated_demo' ||
          result['data_status'] != 'ready' ||
          DateTime.tryParse(result['as_of'] as String) == null) {
        throw SellerFailure.unavailable;
      }
      return parse(result['data'] as Map<String, dynamic>);
    } on SellerFailure {
      rethrow;
    } catch (_) {
      throw SellerFailure.unavailable;
    }
  }

  SellerStatus _status(Map<String, dynamic> data) {
    final state = SellerState.values.byName(data['state']);
    final id = data['application_id'] as String?;
    final reason = data['reason'];
    if (id != null && (!_uuid.hasMatch(id) || state == SellerState.none) ||
        id == null &&
            state != SellerState.none &&
            state != SellerState.active ||
        (state == SellerState.rejected) != (reason != null)) {
      throw SellerFailure.unavailable;
    }
    return (
      state: state,
      id: id,
      rejection: reason == null
          ? null
          : SellerDecision.values.singleWhere(
              (value) => value.reason == reason,
            ),
    );
  }

  Future<SellerStatus> status() => _request('STATUS', {}, _status);
  Future<SellerStatus> apply(
    SellerBusiness business,
    SellerVolume volume, {
    required String? previousId,
    required bool confirmed,
  }) {
    if (!confirmed) throw SellerFailure.denied;
    return _request(
      'APPLY',
      {
        'business': business.code,
        'volume': volume.name,
        'confirmed': confirmed,
        'previous_id': previousId,
      },
      (data) {
        final result = _status(data);
        if (result.state != SellerState.pending) {
          throw SellerFailure.unavailable;
        }
        return result;
      },
    );
  }

  Future<SellerQueue> queue() => _request('QUEUE', {}, (data) {
    final items = data['items'] as List;
    if (items.length > 25) throw SellerFailure.unavailable;
    final ids = <String>{};
    return (
      hasMore: data['has_more'] as bool,
      items: items
          .map<SellerApplication>((item) {
            final id = item['application_id'] as String;
            if (!_uuid.hasMatch(id) || !ids.add(id)) {
              throw SellerFailure.unavailable;
            }
            return (
              id: id,
              business: SellerBusiness.values.singleWhere(
                (v) => v.code == item['business'],
              ),
              volume: SellerVolume.values.byName(item['volume']),
              submittedAt: DateTime.parse(item['submitted_at']).toLocal(),
            );
          })
          .toList(growable: false),
    );
  });

  Future<void> review(String id, SellerDecision choice) => _request<void>(
    'REVIEW',
    {
      'application_id': id,
      'decision': choice.outcome,
      'reason': choice.reason,
      'confirmed': true,
    },
    (data) {
      if (data['application_id'] != id || data['decision'] != choice.outcome) {
        throw SellerFailure.unavailable;
      }
    },
  );
}
