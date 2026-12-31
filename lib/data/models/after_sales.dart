import 'dart:convert';
import 'dart:typed_data';

const cancellationReasons = {
  'wrong_address': 'Alamat atau penerima keliru',
  'wrong_variant': 'Ukuran, varian, atau jumlah salah pilih',
  'duplicate': 'Pesanan tercatat dua kali',
  'shipping_delay': 'Batas waktu pengiriman terlewati',
  'changed_mind': 'Kebutuhan berubah sebelum dikirim',
};
const complaintReasons = {
  'damaged': 'Barang rusak atau kemasan bocor',
  'wrong_item': 'Produk atau varian berbeda dari pesanan',
  'incomplete': 'Jumlah atau isi paket kurang',
  'missing_package': 'Paket belum sampai ke penerima',
};
const caseLabels = {
  ...cancellationReasons,
  ...complaintReasons,
  'requested': 'Permintaan pembatalan',
  'check_delivery':
      'Periksa resi dan tanyakan kepada penerima di alamat tujuan.',
  'check_contents':
      'Periksa kembali seluruh lapisan kemasan dan cocokkan isinya dengan nota.',
  'reopen': 'Solusi belum membantu. Perlu ditinjau lagi.',
  'accept_solution': 'Solusi diterima pembeli',
  'approve_refund': 'Pengembalian dana disetujui',
  'cancel_refund': 'Pembatalan disetujui',
};

class ClaimEvidence {
  const ClaimEvidence(this.reason, this.description, this.photo);
  final String reason;
  final String description;
  final Uint8List photo;
  static int words(String text) => text
      .split(RegExp(r'\s+'))
      .where((word) => RegExp(r'\p{L}{2}', unicode: true).hasMatch(word))
      .length;
  static bool sensitive(String text) =>
      RegExp(r'@|https?://|www\.|\d{7}', caseSensitive: false).hasMatch(text);
  Map<String, Object> encode() => {
    'reason': reason,
    'description': description,
    'photo': base64Encode(photo),
  };
}

typedef CaseEvent = ({String action, DateTime at});
typedef CaseItem = ({String orderId, String invoice, CaseEvent event});
typedef CasePage = ({List<CaseItem> items, bool more});
typedef BalanceEntry = ({String invoice, int amount, DateTime at, bool credit});
typedef StoreBalance = ({int balance, List<BalanceEntry> entries});

class OrderSupport {
  const OrderSupport(this.total, this.reason, this.creditedAt, this.history);
  final int total;
  final String? reason;
  final DateTime? creditedAt;
  final List<CaseEvent> history;
  String? get latest => history.lastOrNull?.action;
  bool get blocksReceipt => latest != null && latest != 'accept_solution';
  factory OrderSupport.decode(Map<String, dynamic> data) {
    final history = <CaseEvent>[];
    for (final event in data['history'] as List) {
      final action = event['action'] as String;
      if (event['revision'] != history.length + 1 ||
          !caseLabels.containsKey(action)) {
        throw const FormatException();
      }
      history.add((action: action, at: DateTime.parse(event['at'] as String)));
    }
    final credited = data['credited_at'];
    final total = data['total'] as int;
    if (total <= 0 ||
        (credited != null &&
            ![
              'approve_refund',
              'cancel_refund',
            ].contains(history.lastOrNull?.action))) {
      throw const FormatException();
    }
    return OrderSupport(
      total,
      data['reason'] as String?,
      credited == null ? null : DateTime.parse(credited as String),
      history,
    );
  }
}
