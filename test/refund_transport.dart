import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/fulfillment_repository.dart';

const refundPort = int.fromEnvironment('REFUND_PORT');
Uri _route(String path) =>
    Uri.http('127.0.0.1:${refundPort == 0 ? Uri.base.port : refundPort}', path);

// The test harness supplies real, disposable Auth sessions outside the browser.
// Forward the app's request body and the unmodified Edge response.
class _Bridge extends http.BaseClient {
  _Bridge(this.role);
  final String role;
  final _client = http.Client();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.toString() !=
            '${FulfillmentRepository.localOrigin}/functions/v1/order-fulfillment-v1' ||
        request.method != 'POST') {
      throw StateError('Unexpected destination');
    }
    final forwarded = http.Request('POST', _route(role))
      ..headers['content-type'] = 'application/json'
      ..bodyBytes = await request.finalize().toBytes();
    return _client.send(forwarded);
  }

  @override
  void close() => _client.close();
}

Future<Map<String, dynamic>> refundRequest(String stage) async {
  final response = await http.post(
    _route(stage),
    headers: {'content-type': 'application/json'},
    body: '{}',
  );
  if (response.statusCode != 200) {
    throw StateError('Checkout $stage HTTP ${response.statusCode}');
  }
  return jsonDecode(response.body) as Map<String, dynamic>;
}

FulfillmentRepository refundRepo(
  String role,
  void Function(void Function()) dispose,
) {
  final transport = _Bridge(role);
  dispose(transport.close);
  return FulfillmentRepository(
    client: transport,
    origin: FulfillmentRepository.localOrigin,
    readSession: () => SupabaseSession(userId: role, accessToken: role),
    operator: role == 'staff',
    enabled: true,
  );
}
