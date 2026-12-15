import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/models/product.dart';
import 'package:invoice_app/screens/settings/products_page.dart';
import 'package:invoice_app/services/product_service.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/widgets/product_grid_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('un ancien produit conserve sa catégorie historique au round-trip',
      () async {
    SharedPreferences.setMockInitialValues({
      'products': jsonEncode([
        {
          'id': 'ancien',
          'name': 'Riz',
          'category': 'Céréales',
          'imagePath': 'riz.jpg',
        },
      ]),
    });

    final service = ProductService();
    final loaded = (await service.loadProducts()).single;
    expect(loaded.category, 'Céréales');
    expect(loaded.imagePath, 'riz.jpg');

    await service.updateProduct(
      Product(
        id: loaded.id,
        name: 'Riz local',
        category: loaded.category,
        imagePath: loaded.imagePath,
      ),
    );

    final savedJson = jsonDecode(
            (await SharedPreferences.getInstance()).getString('products')!)
        as List<dynamic>;
    expect(savedJson.single['name'], 'Riz local');
    expect(savedJson.single['category'], 'Céréales');
    expect(savedJson.single['imagePath'], 'riz.jpg');
  });

  testWidgets('créer, modifier et rechercher un produit sans catégorie',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const ProductsPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Catégorie'), findsNothing);
    expect(find.text('Toutes'), findsNothing);

    await tester.tap(find.byTooltip('Ajouter un produit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nom du produit'),
      'Riz parfumé',
    );
    expect(find.text('Catégorie'), findsNothing);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    var products = await ProductService().loadProducts();
    expect(products, hasLength(1));
    expect(products.single.name, 'Riz parfumé');
    expect(products.single.category, isEmpty);

    await tester.tap(find.text('Riz parfumé'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nom du produit'),
      'Riz local',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    products = await ProductService().loadProducts();
    expect(products.single.name, 'Riz local');

    await tester.enterText(find.byType(TextField).first, 'local');
    await tester.pumpAndSettle();
    expect(find.text('Riz local'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'introuvable');
    await tester.pumpAndSettle();
    expect(find.text('Aucun résultat'), findsOneWidget);
  });

  testWidgets('la recherche du sélecteur retrouve tous les produits',
      (tester) async {
    await ProductService().saveProducts([
      Product(id: 'riz', name: 'Riz parfumé', category: 'Céréales'),
      Product(id: 'huile', name: 'Huile rouge', category: 'Épicerie'),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ProductGridSheet(onProductSelected: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Céréales'), findsNothing);
    expect(find.text('Épicerie'), findsNothing);
    expect(find.text('Riz parfumé'), findsOneWidget);
    expect(find.text('Huile rouge'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'huile');
    await tester.pumpAndSettle();

    expect(find.text('Huile rouge'), findsOneWidget);
    expect(find.text('Riz parfumé'), findsNothing);
  });
}
