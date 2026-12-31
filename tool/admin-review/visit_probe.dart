import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:ongkirin/data/services/marketing_visits.dart';

// Invoked by the isolated A5 runner. No credentials in arguments, files or stdout.
Future<void> main() async {
  final input =
      jsonDecode(await stdin.transform(utf8.decoder).join())
          as Map<String, dynamic>;
  final client = http.Client();
  try {
    final visits = MarketingVisits(
      origin: MarketingVisits.localOrigin,
      client: client,
      enabled: true,
      accessToken: () => input['token'] as String,
    );
    visits.openCatalog();
    for (final id in [
      'seller-essentials',
      'koleksi-hadiah',
      'bundling-pilihan',
      'saatnya-restock',
    ]) {
      visits.openCollection(id);
    }
    visits.openDetail(input['product'] as String);
    // No persisted cart increase. Server must ignore the signal.
    visits.afterAdd(input['product'] as String)();
    await visits.drain();
    if (visits.dropped != 0) {
      throw StateError('Some visit events were not delivered');
    }
  } finally {
    client.close();
  }
}
