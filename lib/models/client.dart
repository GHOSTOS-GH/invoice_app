// lib/models/client.dart
// Fiche client : coordonnées, note et prix spéciaux par produit normalisé.

import '../utils/text_utils.dart';

const Object _unset = Object();

class Client {
  final String id;
  final String name;
  final String? phone;
  final String? address;
  final String? note;
  final DateTime createdAt;

  /// Prix spéciaux : clé = nom de produit normalisé ([normalizeKey]).
  final Map<String, int> specialPrices;

  Client({
    String? id,
    required this.name,
    this.phone,
    this.address,
    this.note,
    DateTime? createdAt,
    Map<String, int>? specialPrices,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        createdAt = createdAt ?? DateTime.now(),
        specialPrices = Map<String, int>.unmodifiable(
          specialPrices ?? const <String, int>{},
        );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'phone': phone,
        'address': address,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        'specialPrices': specialPrices,
      };

  /// Lecture rétro-compatible : champs absents = valeurs par défaut.
  factory Client.fromJson(Map<String, dynamic> json) {
    final rawPrices = json['specialPrices'];
    final prices = <String, int>{};
    if (rawPrices is Map) {
      for (final entry in rawPrices.entries) {
        final key = normalizeKey('${entry.key}');
        final raw = entry.value;
        if (key.isEmpty || raw is! num) continue;
        final price = raw.round();
        if (price > 0) prices[key] = price;
      }
    }
    final rawCreated = json['createdAt'];
    return Client(
      id: json['id'] is String ? json['id'] as String : null,
      name: (json['name'] as String?) ?? '',
      phone: json['phone'] as String?,
      address: json['address'] as String?,
      note: json['note'] as String?,
      createdAt: rawCreated is String
          ? (DateTime.tryParse(rawCreated) ?? DateTime.now())
          : DateTime.now(),
      specialPrices: prices,
    );
  }

  Client copyWith({
    String? name,
    Object? phone = _unset,
    Object? address = _unset,
    Object? note = _unset,
    Map<String, int>? specialPrices,
  }) =>
      Client(
        id: id,
        name: name ?? this.name,
        phone: identical(phone, _unset) ? this.phone : phone as String?,
        address:
            identical(address, _unset) ? this.address : address as String?,
        note: identical(note, _unset) ? this.note : note as String?,
        createdAt: createdAt,
        specialPrices: specialPrices ?? this.specialPrices,
      );
}
