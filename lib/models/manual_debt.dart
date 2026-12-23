// lib/models/manual_debt.dart
// Créance manuelle : dette libre (sans facture obligatoire), montant entier
// FCFA > 0, paiements réutilisant le modèle Payment existant.

import 'payment.dart';

int _manualDebtSequence = 0;

String generateManualDebtId() {
  _manualDebtSequence += 1;
  return 'md-${DateTime.now().microsecondsSinceEpoch}-$_manualDebtSequence';
}

class ManualDebt {
  final String id;
  final String clientName;
  final int amount;
  final String? note;
  final DateTime createdAt;
  final String? invoiceId;
  final List<Payment> payments;

  ManualDebt({
    String? id,
    required this.clientName,
    required this.amount,
    this.note,
    required this.createdAt,
    this.invoiceId,
    List<Payment>? payments,
  })  : id = id ?? generateManualDebtId(),
        payments = List<Payment>.unmodifiable(payments ?? const <Payment>[]);

  int get paidTotal => payments.fold<int>(0, (sum, p) => sum + p.amount);

  int get balance {
    final rest = amount - paidTotal;
    return rest < 0 ? 0 : rest;
  }

  bool get isPaid => balance <= 0;

  ManualDebt copyWith({
    String? clientName,
    int? amount,
    String? note,
    DateTime? createdAt,
    String? invoiceId,
    List<Payment>? payments,
  }) =>
      ManualDebt(
        id: id,
        clientName: clientName ?? this.clientName,
        amount: amount ?? this.amount,
        note: note ?? this.note,
        createdAt: createdAt ?? this.createdAt,
        invoiceId: invoiceId ?? this.invoiceId,
        payments: payments ?? this.payments,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'clientName': clientName,
        'amount': amount,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        'invoiceId': invoiceId,
        'payments': payments.map((p) => p.toJson()).toList(),
      };

  /// Lecture rétro-compatible et tolérante : montant arrondi, paiements
  /// optionnels (absents = aucun paiement).
  factory ManualDebt.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawAmount = (json['amount'] as num?)?.round() ?? 0;
    final rawDate = json['createdAt'];
    final rawPayments = json['payments'];
    final parsedPayments = <Payment>[];
    if (rawPayments is List) {
      for (final entry in rawPayments) {
        if (entry is Map) {
          try {
            parsedPayments.add(
              Payment.fromJson(
                entry.map((key, value) => MapEntry('$key', value)),
              ),
            );
          } catch (_) {
            // Paiement illisible ignoré sans bloquer la créance.
          }
        }
      }
    }
    final rawNote = json['note'];
    final rawInvoiceId = json['invoiceId'];
    return ManualDebt(
      id: rawId is String && rawId.trim().isNotEmpty ? rawId : null,
      clientName: (json['clientName'] as String?)?.trim() ?? '',
      amount: rawAmount < 0 ? 0 : rawAmount,
      note: rawNote is String && rawNote.trim().isNotEmpty
          ? rawNote.trim()
          : null,
      createdAt: rawDate is String
          ? (DateTime.tryParse(rawDate) ?? DateTime.now())
          : DateTime.now(),
      invoiceId: rawInvoiceId is String && rawInvoiceId.trim().isNotEmpty
          ? rawInvoiceId
          : null,
      payments: parsedPayments,
    );
  }
}
