import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/formatting/formatters.dart';
import 'package:ongkirin/core/invoice/invoice_document.dart';
import 'package:ongkirin/data/models/order_detail.dart';

void main() {
  test(
    'invoice document includes server order totals and escaped identity',
    () {
      final detail = OrderDetail.fromJson(
        {
          'id': 'order-1',
          'invoice_number': 'ONG-001',
          'status': 'processing',
          'payment_status': 'paid',
          'subtotal': 3500,
          'shipping_cost': 5000,
          'total': 8500,
          'recipient_name': 'A <B',
          'recipient_phone': '08123456789',
          'shipping_address': 'Jalan Demo',
          'courier_name': 'Wahana',
          'courier_service': 'Express',
          'created_at': '2026-12-22T08:00:00Z',
        },
        lines: [
          OrderLineSnapshot.fromJson({
            'id': 'line-1',
            'product_name': 'Bubble mailer',
            'quantity': 1,
            'unit_price': 3500,
            'subtotal': 3500,
          }),
        ],
      );

      final html = InvoiceDocument.html(detail);
      expect(InvoiceDocument.fileName(detail), 'ONG-001.html');
      expect(html, contains('ONG-001'));
      expect(html, contains('Rp 8.500'));
      expect(html, contains('A &lt;B'));
      expect(html, contains('Bubble mailer'));
      expect(html, contains('Wahana'));
    },
  );

  test('OngkirinFormatters.eta localizes English provider durations', () {
    expect(OngkirinFormatters.eta('2-3 day'), '2–3 hari');
    expect(OngkirinFormatters.eta('1 days'), '1 hari');
    expect(OngkirinFormatters.eta('2-4 hours'), '2–4 jam');
    expect(OngkirinFormatters.eta('45 min'), '45 menit');
    expect(OngkirinFormatters.eta('1-2 week'), '1–2 minggu');
    expect(OngkirinFormatters.eta('Hari ini'), 'Hari ini');
    expect(OngkirinFormatters.eta('  '), '—');
  });
}
