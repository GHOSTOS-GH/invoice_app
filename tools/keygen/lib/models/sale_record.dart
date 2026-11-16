import 'package:license_core/license_core.dart';

class SaleRecord {
  const SaleRecord({
    required this.createdAt,
    required this.requestCode,
    required this.activationKey,
    required this.paidAmount,
    this.clientName = '',
    this.note = '',
  });

  final DateTime createdAt;
  final RequestCode requestCode;
  final ActivationKey activationKey;
  final int paidAmount;
  final String clientName;
  final String note;

  Map<String, Object> toJson() => {
    'createdAtMs': createdAt.toUtc().millisecondsSinceEpoch,
    'requestCode': requestCode.value,
    'activationKey': activationKey.value,
    'paidAmount': paidAmount,
    'clientName': clientName,
    'note': note,
  };

  static SaleRecord fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Une vente importée est invalide.');
    }
    final createdAtMs = value['createdAtMs'];
    final paidAmount = value['paidAmount'];
    final requestCode = value['requestCode'];
    final activationKey = value['activationKey'];
    final clientName = value['clientName'];
    final note = value['note'];
    if (createdAtMs is! int ||
        paidAmount is! int ||
        paidAmount < 0 ||
        requestCode is! String ||
        activationKey is! String ||
        clientName is! String ||
        note is! String) {
      throw const FormatException('Une vente importée est invalide.');
    }
    return SaleRecord(
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs, isUtc: true),
      requestCode: RequestCode.parse(requestCode),
      activationKey: ActivationKey.parse(activationKey),
      paidAmount: paidAmount,
      clientName: clientName,
      note: note,
    );
  }
}
