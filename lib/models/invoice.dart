// lib/models/invoice.dart
import 'dart:collection';

import 'payment.dart';

export 'payment.dart';

/// Prix d'un article provisoire : laissé vide, il vaut 1 FCFA et la ligne
/// porte alors la mention « Prix à confirmer ».
const int kProvisionalPrice = 1;

/// Compteur monotone garantissant l'unicité de deux ids générés dans la même
/// microseconde.
int _invoiceItemIdSequence = 0;

/// Identifiant stable d'un article : compteur + horodatage en microsecondes.
/// Il sert de clé d'interface (lignes éditables, suppression par glissement)
/// et ne participe ni aux calculs ni aux exports.
String generateInvoiceItemId() {
  _invoiceItemIdSequence += 1;
  return '${DateTime.now().microsecondsSinceEpoch}-$_invoiceItemIdSequence';
}

class InvoiceItem {
  /// Identifiant stable de l'article. Conservé par [copyWith] et écrit dans le
  /// JSON ; les anciens articles sans id en reçoivent un au chargement.
  final String id;

  final String name;
  final int quantity;

  /// Prix unitaire en FCFA (toujours entier, jamais de décimal).
  final int unitPrice;

  InvoiceItem({
    String? id,
    required this.name,
    required this.quantity,
    required this.unitPrice,
  }) : id = id ?? generateInvoiceItemId();

  /// Sous-total de la ligne en FCFA (entier).
  int get subtotal => quantity * unitPrice;

  /// Vrai si le prix n'a pas été confirmé (prix = 1 FCFA par défaut).
  bool get isProvisional => unitPrice == kProvisionalPrice;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'quantity': quantity,
        'unitPrice': unitPrice,
      };

  /// Lit un article, y compris depuis les anciens JSON qui contenaient des
  /// prix décimaux (99.99 → 100) ou pas d'id : le chargement ne doit jamais
  /// échouer.
  factory InvoiceItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    return InvoiceItem(
      id: rawId is String && rawId.trim().isNotEmpty ? rawId : null,
      name: json['name'] as String,
      quantity: (json['quantity'] as num?)?.round() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.round() ?? 0,
    );
  }

  InvoiceItem copyWith({
    String? id,
    String? name,
    int? quantity,
    int? unitPrice,
  }) =>
      InvoiceItem(
        id: id ?? this.id,
        name: name ?? this.name,
        quantity: quantity ?? this.quantity,
        unitPrice: unitPrice ?? this.unitPrice,
      );
}

/// Statut d'une facture. Aucune couleur ici : l'apparence vient de
/// `statusStyle(context, status)` (lib/theme/app_colors.dart), et le PDF
/// possède son propre mapping.
enum InvoiceStatus {
  enCours('En cours'),
  enLivraison('En livraison'),
  livree('Livrée'),
  archivee('Archivée');

  final String label;

  const InvoiceStatus(this.label);
}

class Invoice {
  final String id;
  final String clientName;
  final DateTime createdAt;
  final List<InvoiceItem> _items;
  final InvoiceStatus status;
  final String? notes;

  /// Remise accordée sur la facture, en FCFA (0 = aucune). Entier.
  final int discount;

  /// Taux de TVA en pourcentage (0 = aucune). Seul montant non entier du
  /// modèle : c'est un pourcentage, pas une somme d'argent.
  final double taxRate;

  /// Paiements encaissés. null = facture « non suivie » (ancien JSON sans la
  /// clé `payments`) ; une liste, même vide, = suivi activé.
  final List<Payment>? _payments;

  Invoice({
    required this.id,
    required this.clientName,
    required this.createdAt,
    required List<InvoiceItem> items,
    this.status = InvoiceStatus.enCours,
    this.notes,
    this.discount = 0,
    this.taxRate = 0,
    List<Payment>? payments,
  })  : _items = List.unmodifiable(items),
        _payments =
            payments == null ? null : List<Payment>.unmodifiable(payments);

  /// Paiements de la facture, ou null si le suivi est désactivé.
  List<Payment>? get payments {
    final list = _payments;
    return list == null ? null : UnmodifiableListView<Payment>(list);
  }

  bool get isPaymentTracked => _payments != null;

  int get paidTotal {
    final list = _payments;
    if (list == null) return 0;
    return list.fold(0, (sum, payment) => sum + payment.amount);
  }

  /// Reste à payer (jamais négatif).
  int get balance {
    final diff = payableTotal - paidTotal;
    return diff < 0 ? 0 : diff;
  }

  /// Trop-perçu éventuel (0 si aucun).
  int get overpaid {
    final diff = paidTotal - payableTotal;
    return diff < 0 ? 0 : diff;
  }

  PaymentStatus get paymentStatus {
    if (!isPaymentTracked) return PaymentStatus.untracked;
    if (payableTotal <= 0 || paidTotal >= payableTotal) {
      return PaymentStatus.paid;
    }
    if (paidTotal <= 0) return PaymentStatus.unpaid;
    return PaymentStatus.partial;
  }

  UnmodifiableListView<InvoiceItem> get items => UnmodifiableListView(_items);

  /// Sous-total = somme des articles (avant remise et TVA).
  int get total => _items.fold(0, (sum, item) => sum + item.subtotal);

  /// Alias lisible de [total] : sous-total de la facture, en FCFA.
  int get subtotal => total;

  /// Remise réellement appliquée : jamais négative, jamais supérieure au
  /// sous-total (les anciennes données peuvent contenir une remise trop
  /// grande).
  int get discountApplied {
    if (discount <= 0) return 0;
    return discount > total ? total : discount;
  }

  /// Montant de la TVA = (sous-total − remise appliquée) × taux / 100,
  /// arrondi à l'entier le plus proche (FCFA).
  int get taxAmount => ((total - discountApplied) * taxRate / 100).round();

  /// Total à payer = sous-total − remise + TVA. C'est LE montant de
  /// référence : il doit être utilisé partout (écrans, PDF, reçu, CSV).
  int get payableTotal => total - discountApplied + taxAmount;

  bool get hasBreakdown => discount > 0 || taxRate > 0;

  int get totalQuantity => _items.fold(0, (sum, item) => sum + item.quantity);

  Map<String, dynamic> toJson() => {
        'id': id,
        'clientName': clientName,
        'createdAt': createdAt.toIso8601String(),
        'items': _items.map((e) => e.toJson()).toList(),
        'status': status.name,
        'notes': notes,
        'discount': discount,
        'taxRate': taxRate,
        if (_payments != null)
          'payments': _payments.map((p) => p.toJson()).toList(),
      };

  /// Lit une facture, y compris depuis les anciens JSON (prix 99.99,
  /// remise 10.5…) : les montants sont arrondis via `.round()`.
  ///
  /// Un JSON SANS la clé `payments` donne une facture non suivie (null).
  factory Invoice.fromJson(Map<String, dynamic> json) => Invoice(
        id: json['id'] as String,
        clientName: json['clientName'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        items: (json['items'] as List)
            .map((e) => InvoiceItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        status: InvoiceStatus.values.firstWhere(
          (e) => e.name == (json['status'] ?? 'enCours'),
          orElse: () => InvoiceStatus.enCours,
        ),
        notes: json['notes'] as String?,
        discount: (json['discount'] as num?)?.round() ?? 0,
        taxRate: (json['taxRate'] as num?)?.toDouble() ?? 0,
        payments: json['payments'] is List
            ? (json['payments'] as List)
                .whereType<Map>()
                .map((e) => Payment.fromJson(e.cast<String, dynamic>()))
                .toList()
            : null,
      );

  static const Object _paymentsUnset = Object();

  /// [payments] : omis = inchangé ; `null` = rendre la facture non suivie.
  Invoice copyWith({
    String? id,
    String? clientName,
    DateTime? createdAt,
    List<InvoiceItem>? items,
    InvoiceStatus? status,
    String? notes,
    int? discount,
    double? taxRate,
    Object? payments = _paymentsUnset,
  }) =>
      Invoice(
        id: id ?? this.id,
        clientName: clientName ?? this.clientName,
        createdAt: createdAt ?? this.createdAt,
        items: items ?? _items,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        discount: discount ?? this.discount,
        taxRate: taxRate ?? this.taxRate,
        payments: identical(payments, _paymentsUnset)
            ? _payments
            : (payments == null
                ? null
                : List<Payment>.from(payments as Iterable)),
      );
}
