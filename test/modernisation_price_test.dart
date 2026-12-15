// Tests du pré-remplissage du prix : priorité des 4 sources et mémorisation.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/screens/new_invoice_screen.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/theme/app_theme.dart';

const String _products = '''
[
  {"id": "p-riz", "name": "Riz parfumé", "defaultPrice": 1000},
  {"id": "p-sucre", "name": "Sucre"}
]
''';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: NewInvoiceScreen(onInvoiceCreated: () {}),
    ),
  );
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _openPanel(WidgetTester tester) async {
  await tester.tap(find.text('Ajouter un article'));
  await tester.pumpAndSettle();
}

Future<void> _selectProduct(WidgetTester tester, String name) async {
  await tester.tap(find.text('Appuyez pour choisir un produit'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

TextField _priceField(WidgetTester tester) =>
    tester.widget<TextField>(find.widgetWithText(TextField, 'Prix unitaire (FCFA)'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'products': _products,
      'history_client_names': ['Aïssatou Diop', 'Mamadou Diallo'],
    });
    HistoryService.resetCacheForTests();
    ClientService.instance.resetForTests();
  });

  Future<void> seed(WidgetTester tester) async {
    await tester.runAsync(() async {
      InvoiceRepository().resetForTests();
      await InvoiceRepository().load();
      await InvoiceRepository().replaceAll([
        Invoice(
          id: 'inv-mamadou',
          clientName: 'Mamadou Diallo',
          createdAt: DateTime(2026, 10, 12, 9),
          items: [
            InvoiceItem(name: 'Riz parfumé', quantity: 1, unitPrice: 1200),
          ],
        ),
        Invoice(
          id: 'inv-aissatou',
          clientName: 'Aïssatou Diop',
          createdAt: DateTime(2026, 10, 5, 9),
          items: [
            InvoiceItem(name: 'Riz parfumé', quantity: 1, unitPrice: 900),
          ],
        ),
      ]);
      await ClientService.instance.load();
      // Prix spécial et fiche pour un client sans facture.
      await ClientService.instance.setSpecialPrice(
        'Mamadou Diallo',
        'Riz parfumé',
        800,
      );
      await ClientService.instance.saveInfo('Nouveau Client', note: 'À suivre');
      await HistoryService().getClientNames();
    });
  }

  Future<void> enterClient(WidgetTester tester, String name) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'Nom du client (optionnel)'),
      name,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('1. prix spécial du client prioritaire', (tester) async {
    await seed(tester);
    await _pump(tester);
    await _openPanel(tester);
    await _selectProduct(tester, 'Riz parfumé');
    await enterClient(tester, 'Mamadou Diallo');
    expect(_priceField(tester).controller!.text, '800');
    expect(find.text('Prix spécial'), findsOneWidget);
  });

  testWidgets('2. dernière vente à ce client', (tester) async {
    await seed(tester);
    await _pump(tester);
    await _openPanel(tester);
    await _selectProduct(tester, 'Riz parfumé');
    await enterClient(tester, 'Aïssatou Diop');
    expect(_priceField(tester).controller!.text, '900');
    expect(find.text('Dernier prix, le 05/10/2026'), findsOneWidget);
  });

  testWidgets('3. prix par défaut du produit', (tester) async {
    await seed(tester);
    await _pump(tester);
    await _openPanel(tester);
    await _selectProduct(tester, 'Riz parfumé');
    await enterClient(tester, 'Nouveau Client');
    expect(_priceField(tester).controller!.text, '1000');
    expect(find.text('Prix par défaut'), findsOneWidget);
  });

  testWidgets('4. aucune source : prix vide, puis 1 FCFA à l’ajout',
      (tester) async {
    await seed(tester);
    await _pump(tester);
    await _openPanel(tester);
    await _selectProduct(tester, 'Sucre');
    expect(_priceField(tester).controller!.text, isEmpty);
    expect(find.text('Prix par défaut'), findsNothing);
    expect(find.text('Prix spécial'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'Quantité *'),
      '2',
    );
    await tester.tap(find.text('Ajouter l\'article'));
    await tester.pumpAndSettle();
    // Prix vide = 1 FCFA, badge « Prix à confirmer » sur la ligne et la barre.
    expect(find.text('Prix à confirmer'), findsWidgets);
    expect(find.textContaining('1 prix à confirmer'), findsOneWidget);
  });

  testWidgets('case « Mémoriser ce prix pour {client} » décochée par défaut',
      (tester) async {
    await seed(tester);
    await _pump(tester);
    await _openPanel(tester);
    await _selectProduct(tester, 'Riz parfumé');
    await enterClient(tester, 'Nouveau Client');
    // Suggestion = 1000 (prix par défaut) : aucune case tant que le prix
    // saisi ne diffère pas.
    expect(
      find.text('Mémoriser ce prix pour Nouveau Client'),
      findsNothing,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Prix unitaire (FCFA)'),
      '1500',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Mémoriser ce prix pour Nouveau Client'),
      findsOneWidget,
    );
    final checkbox = tester.widget<CheckboxListTile>(
      find.byType(CheckboxListTile),
    );
    expect(checkbox.value, isFalse);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Quantité *'),
      '1',
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Ajouter l\'article'));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pumpAndSettle();
    expect(
      ClientService.instance.specialPriceFor('Nouveau Client', 'Riz parfumé'),
      1500,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
