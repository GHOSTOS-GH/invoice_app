import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:invoice_app/models/product.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/widgets/product_form_dialog.dart';

void main() {
  testWidgets('propose caméra et galerie et explique un refus caméra',
      (tester) async {
    ImageSource? pickedSource;
    var permissionRequests = 0;
    var settingsOpened = false;
    var denyGallery = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ProductFormDialog(
            onSave: (_) async {},
            pickImage: (source) async {
              pickedSource = source;
              if (denyGallery) {
                throw PlatformException(code: 'photo_access_denied');
              }
              return null;
            },
            requestCameraPermission: () async {
              permissionRequests++;
              return false;
            },
            openSettings: () async {
              settingsOpened = true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final photoArea = find.byIcon(Icons.add_photo_alternate_outlined).first;
    await tester.tap(photoArea);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Prendre une photo'), findsOneWidget);
    expect(find.text('Choisir dans la galerie'), findsOneWidget);

    await tester.tap(find.text('Choisir dans la galerie'));
    await tester.pumpAndSettle();
    expect(pickedSource, ImageSource.gallery);
    expect(permissionRequests, 0);

    await tester.tap(photoArea);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prendre une photo'));
    await tester.pumpAndSettle();

    expect(permissionRequests, 1);
    expect(
      find.textContaining('Accès à la caméra refusé'),
      findsOneWidget,
    );
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    expect(settingsOpened, isTrue);
    expect(pickedSource, ImageSource.gallery);

    denyGallery = true;
    await tester.tap(photoArea);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choisir dans la galerie'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Impossible d’accéder aux images'),
      findsOneWidget,
    );
  });

  testWidgets('le choix supprimer retire la photo au prochain enregistrement',
      (tester) async {
    Product? savedProduct;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ProductFormDialog(
            product: Product(
              id: 'p1',
              name: 'Riz',
              imagePath: 'ancienne.jpg',
            ),
            onSave: (product) async => savedProduct = product,
          ),
        ),
      ),
    );

    expect(
      tester
          .widget<ProductFormDialog>(find.byType(ProductFormDialog))
          .product
          ?.imagePath,
      'ancienne.jpg',
    );
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    expect(find.text('Prendre une photo'), findsOneWidget);
    expect(find.text('Supprimer la photo'), findsOneWidget);
    await tester.tap(find.text('Supprimer la photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(savedProduct?.imagePath, isNull);
  });
}
