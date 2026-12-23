// Vérifie que les quatre alignements (catégories, photo produit, confirmation
// de statut, nombre d'unités) sont actifs dans les deux éditions.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/models/product.dart';
import 'package:invoice_app/models/receipt_settings.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/screens/onboarding_screen.dart';
import 'package:invoice_app/screens/settings/products_page.dart';
import 'package:invoice_app/services/auth_service.dart';
import 'package:invoice_app/services/backup_service.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/product_service.dart';
import 'package:invoice_app/services/receipt_settings_service.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/widgets/product_form_dialog.dart';
import 'package:invoice_app/widgets/product_grid_sheet.dart';

Invoice _invoice(
  String id,
  InvoiceStatus status, {
  int itemCount = 3,
  int day = 1,
}) =>
    Invoice(
      id: id,
      clientName: 'Client $id',
      createdAt: DateTime(2026, 11, day, 9),
      items: List<InvoiceItem>.generate(
        itemCount,
        (index) => InvoiceItem(
          id: '$id-item-$index',
          name: 'Article $index',
          quantity: 1,
          unitPrice: 500,
        ),
      ),
      status: status,
    );

Future<void> _pumpHistory(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _tapLabel(WidgetTester tester, String label) async {
  final finder = find.text(label);
  tester.testTextInput.hide();
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('fr_FR', null);
  });

  for (final edition in Edition.values) {
    group('édition ${edition.name}', () {
      setUp(() {
        Edition.debugOverride = edition;
        SharedPreferences.setMockInitialValues({});
        InvoiceRepository().resetForTests();
        ReceiptSettingsService.settingsNotifier.value =
            ReceiptSettings.defaults();
        DocumentSettingsService.settingsNotifier.value =
            DocumentSettings.defaultsFor(edition);
      });

      tearDown(Edition.resetOverride);

      testWidgets('le formulaire produit ne demande pas de catégorie',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: ProductFormDialog(onSave: (_) async {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Catégorie'), findsNothing);
        // Nom du produit + prix par défaut (FCFA).
        expect(find.byType(TextField), findsNWidgets(2));

        await tester.tap(find.byIcon(Icons.add_photo_alternate_outlined));
        await tester.pumpAndSettle();

        expect(find.text('Prendre une photo'), findsOneWidget);
        expect(find.text('Choisir dans la galerie'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('la page Produits trie et ne montre aucune catégorie',
          (tester) async {
        tester.view.physicalSize = const Size(220, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await ProductService().saveProducts([
          Product(id: 'z', name: 'Zeste', category: 'Ancienne'),
          Product(id: 'a', name: 'Abricot', category: 'Ancienne'),
        ]);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const ProductsPage(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Catégorie'), findsNothing);
        expect(find.text('Ancienne'), findsNothing);
        expect(
          tester.getTopLeft(find.text('Abricot')).dy,
          lessThan(tester.getTopLeft(find.text('Zeste')).dy),
        );

        await tester.tap(find.byTooltip('Ajouter un produit'));
        await tester.pumpAndSettle();
        expect(find.text('Catégorie'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('le sélecteur de produit trie et ne montre aucune catégorie',
          (tester) async {
        tester.view.physicalSize = const Size(180, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await ProductService().saveProducts([
          Product(id: 'z', name: 'Zeste', category: 'Ancienne'),
          Product(id: 'a', name: 'Abricot', category: 'Ancienne'),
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

        expect(find.text('Catégorie'), findsNothing);
        expect(find.text('Ancienne'), findsNothing);
        expect(
          tester.getTopLeft(find.text('Abricot')).dy,
          lessThan(tester.getTopLeft(find.text('Zeste')).dy),
        );
      });

      test('une ancienne sauvegarde avec catégories se restaure sans erreur',
          () async {
        const ancienneSauvegarde = '''
        {
          "app": "Gestion de Factures",
          "backupVersion": "1.0",
          "invoices": [],
          "products": [
            {"id": "p1", "name": "Riz", "category": "Céréales"}
          ]
        }
        ''';

        final temp = await Directory.systemTemp.createTemp('alignement_');
        addTearDown(() => temp.delete(recursive: true));

        final result = await BackupService(
          documentsDirectory: () async => temp,
        ).restoreFromJson(ancienneSauvegarde);

        expect(result.productCount, 1);
        final products = await ProductService().loadProducts();
        expect(products.single.name, 'Riz');
        expect(products.single.category, 'Céréales');
      });

      testWidgets('l’étape Premiers produits ne demande pas de catégorie',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: OnboardingScreen(
              onCompleted: () async {},
              authService: AuthService(edition: Edition.client),
              documentSettingsService:
                  DocumentSettingsService(edition: Edition.client),
              receiptSettingsService: ReceiptSettingsService(),
              productService: ProductService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _tapLabel(tester, 'Suivant');
        await tester.enterText(find.byType(TextField).first, 'Boutique Test');
        await _tapLabel(tester, 'Suivant');
        await _tapLabel(tester, 'Passer');
        await _tapLabel(tester, 'Suivant');
        await _tapLabel(tester, 'Suivant');
        await _tapLabel(tester, 'Suivant');

        expect(find.text('Premiers produits'), findsOneWidget);
        expect(find.text('Catégorie'), findsNothing);
        expect(find.byType(TextField), findsOneWidget);
      });

      testWidgets(
          'le nombre d’unités s’affiche au singulier et au pluriel sans débordement',
          (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.runAsync(
          () => InvoiceRepository().replaceAll([
            _invoice('un', InvoiceStatus.enCours, itemCount: 1, day: 1),
            _invoice('trois', InvoiceStatus.enCours, itemCount: 3, day: 2),
          ]),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: HistoryScreen(onInvoiceUpdated: () {}),
          ),
        );
        await _pumpHistory(tester);

        expect(find.text('1 unité'), findsOneWidget);
        expect(find.text('3 unités'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'Annuler n’applique rien, Confirmer persiste sans mélanger deux glissements',
          (tester) async {
        tester.view.physicalSize = const Size(430, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final repository = InvoiceRepository();
        await tester.runAsync(
          () => repository.replaceAll([
            _invoice('alpha', InvoiceStatus.enCours, day: 1),
            _invoice('beta', InvoiceStatus.enCours, day: 2),
          ]),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: HistoryScreen(onInvoiceUpdated: () {}),
          ),
        );
        await _pumpHistory(tester);

        Future<void> swipe(String id, {required bool confirm}) async {
          final card = find.byKey(Key('swipe_$id'));
          await tester.ensureVisible(card);
          await tester.drag(card, const Offset(500, 0));
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.byType(AlertDialog), findsOneWidget);
          await tester.tap(find.text(confirm ? 'Confirmer' : 'Annuler'));
          await tester.pumpAndSettle();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          for (var frame = 0; frame < 5; frame++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        await swipe('alpha', confirm: true);
        expect(
          repository.invoices
              .singleWhere((invoice) => invoice.id == 'alpha')
              .status,
          InvoiceStatus.enLivraison,
        );
        expect(find.text('ANNULER'), findsNothing);

        await swipe('beta', confirm: false);
        expect(
          repository.invoices
              .singleWhere((invoice) => invoice.id == 'beta')
              .status,
          InvoiceStatus.enCours,
        );
        await swipe('beta', confirm: true);

        expect(
          repository.invoices
              .singleWhere((invoice) => invoice.id == 'beta')
              .status,
          InvoiceStatus.enLivraison,
        );
        expect(
          repository.invoices
              .singleWhere((invoice) => invoice.id == 'alpha')
              .status,
          InvoiceStatus.enLivraison,
        );

        final stored = jsonDecode(
          (await SharedPreferences.getInstance()).getString('invoices')!,
        ) as List<dynamic>;
        final storedBeta = stored.firstWhere(
          (entry) => (entry as Map<String, dynamic>)['id'] == 'beta',
        ) as Map<String, dynamic>;
        expect(storedBeta['status'], InvoiceStatus.enLivraison.name);
      });
    });
  }
}
