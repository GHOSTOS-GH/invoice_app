// lib/models/payment.dart
// Paiements encaissés sur une facture : moyens, montant entier FCFA, date.

int _paymentSequence = 0;

String generatePaymentId() {
  _paymentSequence += 1;
  return 'pay-${DateTime.now().microsecondsSinceEpoch}-$_paymentSequence';
}

enum PaymentMethod {
  especes('Espèces'),
  wave('Wave'),
  orangeMoney('Orange Money'),
  freeMoney('Free Money'),
  virement('Virement'),
  autre('Autre');

  final String label;

  const PaymentMethod(this.label);

  static PaymentMethod fromName(String? name) => PaymentMethod.values
      .firstWhere((value) => value.name == name, orElse: () => autre);
}

/// Un encaissement lié à une facture. Tous les montants sont des entiers FCFA.
class Payment {
  final String id;
  final int amount;
  final DateTime date;
  final PaymentMethod method;
  final String? note;

  Payment({
    String? id,
    required this.amount,
    required this.date,
    required this.method,
    this.note,
  }) : id = id ?? generatePaymentId();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'amount': amount,
        'date': date.toIso8601String(),
        'method': method.name,
        'note': note,
      };

  /// Lecture rétro-compatible : montant ramené à un entier positif.
  factory Payment.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawAmount = (json['amount'] as num?)?.round() ?? 0;
    final rawDate = json['date'];
    return Payment(
      id: rawId is String && rawId.trim().isNotEmpty ? rawId : null,
      amount: rawAmount < 0 ? 0 : rawAmount,
      date: rawDate is String
          ? (DateTime.tryParse(rawDate) ?? DateTime.now())
          : DateTime.now(),
      method: PaymentMethod.fromName(json['method'] as String?),
      note: json['note'] as String?,
    );
  }

  Payment copyWith({
    int? amount,
    DateTime? date,
    PaymentMethod? method,
    String? note,
  }) =>
      Payment(
        id: id,
        amount: amount ?? this.amount,
        date: date ?? this.date,
        method: method ?? this.method,
        note: note ?? this.note,
      );
}

/// État de paiement d'une facture.
enum PaymentStatus {
  untracked('Non suivie'),
  unpaid('Impayée'),
  partial('Acompte'),
  paid('Payée');

  final String label;

  const PaymentStatus(this.label);
}
