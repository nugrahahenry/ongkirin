import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/supabase_config.dart';

/// Bounded, session-scoped signals. The A5 server owns deduplication, date,
/// conversion and payment attribution. Nothing is persisted on the device.
class MarketingVisits {
  MarketingVisits({
    required this.client,
    required this.accessToken,
    required this.origin,
    required this.enabled,
  });

  static const localOrigin = 'http://127.0.0.1:56821';
  static const _collections = {
    'seller-essentials',
    'koleksi-hadiah',
    'bundling-pilihan',
    'saatnya-restock',
  };
  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$',
  );
  final http.Client client;
  final String? Function() accessToken;
  final String origin;
  final bool enabled;
  Future<void> _tail = Future.value();
  int _pending = 0;
  int _epoch = 0;
  int dropped = 0;

  void openCatalog() => _queue({'operation': 'CATALOG'});

  void openCollection(String? id) {
    if (id != null && _collections.contains(id)) {
      _queue({'operation': 'COLLECTION', 'collection': id});
    }
  }

  void openDetail(String id) {
    if (_uuid.hasMatch(id)) _queue({'operation': 'DETAIL', 'product_id': id});
  }

  /// Bind before the cart write to prevent a delayed action crossing accounts.
  void Function() afterAdd(String id) {
    final epoch = _epoch;
    return () {
      if (epoch == _epoch && _uuid.hasMatch(id)) {
        _queue({'operation': 'CART', 'product_id': id});
      }
    };
  }

  void reset() => _epoch++;
  Future<void> drain() => _tail;

  void _queue(Map<String, String> body) {
    if (!enabled) return;
    if (SupabaseConfig.hostedBuild
        ? !SupabaseConfig.hostedMarketing || origin != SupabaseConfig.projectUrl
        : origin != localOrigin) {
      return;
    }
    final token = accessToken();
    if (token == null || token.isEmpty) return;
    if (_pending >= 16) {
      dropped++;
      return;
    }
    final epoch = _epoch;
    _pending++;
    _tail = _tail.then((_) async {
      try {
        if (epoch != _epoch || token != accessToken()) return;
        final request =
            http.Request(
                'POST',
                Uri.parse('$origin/functions/v1/marketing-events-v1'),
              )
              ..followRedirects = false
              ..headers.addAll({
                if (SupabaseConfig.hostedMarketing) 'apikey': SupabaseConfig.publishableKey,
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              })
              ..body = jsonEncode(body);
        final response = await client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(const Duration(seconds: 3));
        if (response.statusCode != 200) dropped++;
      } catch (_) {
        // Diagnostics are count-only. Never log tokens or block a shopping action.
        dropped++;
      } finally {
        _pending--;
      }
    });
  }
}
