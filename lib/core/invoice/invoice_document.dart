import '../../core/formatting/formatters.dart';
import '../../data/models/order_detail.dart';

class InvoiceDocument {
  const InvoiceDocument._();

  static String fileName(OrderDetail order) {
    final safeNumber = order.invoiceNumber.replaceAll(
      RegExp(r'[^A-Za-z0-9_-]'),
      '_',
    );
    return '${safeNumber.isEmpty ? 'ongkirin-nota' : safeNumber}.html';
  }

  static String html(OrderDetail order) {
    final itemRows = order.lines.isEmpty
        ? '<tr><td colspan="4">Detail item tidak tersedia.</td></tr>'
        : order.lines.map((line) {
            return '<tr>'
                '<td>${_escape(line.productName)}</td>'
                '<td class="number">${line.quantity}</td>'
                '<td class="number">${_escape(OngkirinFormatters.idr(line.unitPrice))}</td>'
                '<td class="number">${_escape(OngkirinFormatters.idr(line.subtotal))}</td>'
                '</tr>';
          }).join();
    final courier = [
      order.courierName,
      order.courierService,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' · ');
    final payment = order.payment;
    return '''<!doctype html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Nota ${_escape(order.invoiceNumber)}</title>
<style>
  :root { color-scheme: light; font-family: Arial, sans-serif; }
  body { margin: 0; padding: 32px; color: #172033; background: #f5faf8; }
  main { max-width: 760px; margin: 0 auto; padding: 32px; background: white; border: 1px solid #d9e9e3; border-radius: 18px; }
  header { display: flex; justify-content: space-between; gap: 24px; border-bottom: 3px solid #138a7d; padding-bottom: 20px; }
  h1 { margin: 0; color: #0f766e; font-size: 28px; }
  h2 { margin: 26px 0 10px; font-size: 16px; color: #172033; }
  p { margin: 5px 0; line-height: 1.45; }
  .muted { color: #64748b; font-size: 13px; }
  .meta { text-align: right; font-size: 13px; }
  table { width: 100%; border-collapse: collapse; margin-top: 12px; }
  th, td { padding: 10px 8px; border-bottom: 1px solid #e2ece8; text-align: left; }
  th { color: #475569; font-size: 12px; text-transform: uppercase; }
  .number { text-align: right; white-space: nowrap; }
  .total { font-size: 18px; font-weight: 700; color: #0f766e; }
  .note { margin-top: 26px; padding: 12px; border-radius: 10px; background: #fff8e7; color: #854d0e; font-size: 12px; }
  @media print { body { padding: 0; background: white; } main { border: 0; } }
</style>
</head>
<body>
<main>
  <header>
    <div><h1>Ongkirin</h1><p class="muted">Nota pesanan</p></div>
    <div class="meta"><strong>${_escape(order.invoiceNumber)}</strong><br>${_escape(_date(order.createdAt))}<br>Status ${_escape(orderStatusLabel(order.statusKind))}</div>
  </header>
  <h2>Penerima</h2>
  <p><strong>${_escape(order.recipientName)}</strong></p>
  <p>${_escape(order.recipientPhone)}</p>
  <p>${_escape(order.shippingAddress)}</p>
  <h2>Pengiriman</h2>
  <p>${_escape(courier.isEmpty ? 'Kurir belum tersedia' : courier)}</p>
  ${order.courierEtd == null ? '' : '<p class="muted">ETD ${_escape(OngkirinFormatters.eta(order.courierEtd))}</p>'}
  ${order.weightGrams == null ? '' : '<p class="muted">Berat ${_escape(OngkirinFormatters.grams(order.weightGrams!))}</p>'}
  <h2>Rincian pesanan</h2>
  <table><thead><tr><th>Item</th><th class="number">Qty</th><th class="number">Harga</th><th class="number">Jumlah</th></tr></thead><tbody>$itemRows</tbody></table>
  <table>
    <tr><td>Subtotal</td><td class="number">${_escape(OngkirinFormatters.idr(order.subtotal))}</td></tr>
    <tr><td>Ongkos kirim</td><td class="number">${_escape(OngkirinFormatters.idr(order.shippingCost))}</td></tr>
    <tr class="total"><td>Total</td><td class="number">${_escape(OngkirinFormatters.idr(order.total))}</td></tr>
  </table>
  <h2>Pembayaran</h2>
  <p>Status ${_escape(order.statusKind == OrderStatusKind.cancelled && order.localCancelledAt != null
        ? order.paymentStatus == 'paid'
              ? 'Lunas · Pesanan dibatalkan · Cek riwayat pengembalian di detail pesanan'
              : 'Belum dibayar · Pesanan dibatalkan'
        : payment?.status ?? order.paymentStatus)}</p>
  ${payment?.provider == null ? '' : '<p class="muted">Provider ${_escape(payment!.provider == 'ongkirin_balance' ? 'Saldo Ongkirin' : payment.provider)}</p>'}
  <div class="note">Nominal dan status pada nota berasal dari snapshot order server Ongkirin.</div>
</main>
</body>
</html>''';
  }

  static String _date(DateTime? value) {
    if (value == null) return '-';
    return value.toLocal().toString();
  }

  static String _escape(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }
}
