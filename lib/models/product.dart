// lib/models/product.dart

class Product {
  final String id;
  String name;
  // Champ conservé uniquement pour lire et réécrire les anciennes données.
  String? category;
  String? imagePath; // chemin local de l'image

  /// Prix par défaut en FCFA (entier), additif : absent des anciens JSON.
  int? defaultPrice;

  Product({
    required this.id,
    required this.name,
    this.category,
    this.imagePath,
    this.defaultPrice,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category ?? '',
        'imagePath': imagePath,
        if (defaultPrice != null) 'defaultPrice': defaultPrice,
      };

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['defaultPrice'];
    final price = rawPrice is num ? rawPrice.round() : null;
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String?,
      imagePath: json['imagePath'] as String?,
      defaultPrice: price != null && price > 0 ? price : null,
    );
  }

  Product copyWith({
    String? name,
    String? category,
    String? imagePath,
    int? defaultPrice,
    bool clearDefaultPrice = false,
  }) =>
      Product(
        id: id,
        name: name ?? this.name,
        category: category ?? this.category,
        imagePath: imagePath ?? this.imagePath,
        defaultPrice:
            clearDefaultPrice ? null : (defaultPrice ?? this.defaultPrice),
      );
}
