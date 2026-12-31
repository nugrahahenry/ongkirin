import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/data/repositories/fulfillment_repository.dart';
import 'package:ongkirin/data/repositories/seller_repository.dart';

void main() {
  const web = 'https://shop.example.org';
  const ref = 'aaaaaaaaaaaaaaaaaaaa';
  const backend = 'https://$ref.supabase.co';
  bool valid(
    String page, {
    String origin = web,
    String url = backend,
    String key = 'sb_publishable_fixture',
  }) => SupabaseConfig.matchesHostedTarget(
    page: Uri.parse(page),
    webOrigin: origin,
    ref: ref,
    backend: url,
    key: key,
  );

  test(
    'Hosted build requires a pinned project and canonical HTTPS web origin',
    () {
      expect(valid('$web/?shop=1#return'), isTrue);
      expect(valid('$web.other.example.org'), isFalse);
      expect(valid('$web:8787'), isFalse);
      expect(valid(web, key: 'not-a-publishable-key'), isFalse);
      expect(valid(web, url: '$backend.other.org'), isFalse);
      for (final origin in [
        'http://shop.example.org',
        'https://localhost',
        'https://a.internal',
        'https://127.0.0.1',
        backend,
      ]) {
        expect(valid(origin, origin: origin), isFalse);
      }
    },
  );

  test('The default app cannot send a session to hosted operations', () {
    expect(SupabaseConfig.hostedAdmin, isFalse);
    expect(SupabaseConfig.hostedMarketing, isFalse);
    expect(SupabaseConfig.hostedSeller, isFalse);
    expect(SupabaseConfig.orderOperations, isFalse);
    expect(SupabaseConfig.orderFields('id'), 'id');
    expect(SellerRepository.supportsOrigin(backend), isFalse);
    expect(FulfillmentRepository.supportsOrigin(backend), isFalse);
  });
}
