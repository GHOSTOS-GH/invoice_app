// test/recette_finale_e2e_test.dart
// Recette finale — parcours bout en bout (widget), deux éditions :
// 1. création avec acompte → Historique (badges) → détail → encaissement du
//    reste → tampon PAYÉE sur le PDF → Dettes mises à jour → fiche client
//    (total dépensé) → rappel WhatsApp (lien construit) ;
// 2. client avec prix spécial → suggestion prioritaire → badge « prix à
//    confirmer » → bandeau au partage.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/screens/client_detail_screen.dart';
import 'package:invoice_app/screens/debts_screen.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/screens/new_invoice_screen.dart';
import 'package:invoice_app/screens/share_invoice_screen.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/contact_launcher.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_image_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/payment_settings_service.dart';
import 'package:invoice_app/services/pdf/invoice_pdf_builder.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/utils/formatters.dart';
import 'package:invoice_app/widgets/product_grid_sheet.dart';

const String _productsJson = '''
[
  {"id": "p-riz", "name": "Riz parfumé", "category": "Céréales", "defaultPrice": 1500},
  {"id": "p-sucre", "name": "Sucre", "category": "Épicerie"}
]
''';

Invoice _invoice(
  String id, {
  required String client,
  required int price,
  List<Payment>? payments,
  DateTime? createdAt,
}) =>
    Invoice(
      id: id,
      clientName: client,
      createdAt:
          createdAt ?? DateTime.now().subtract(const Duration(hours: 3)),
      items: [InvoiceItem(name: 'Riz parfumé', quantity: 1, unitPrice: price)],
      payments: payments,
    );

class _StubRenderer implements InvoiceImageRenderer {
  static final Uint8List _png = Uint8List.fromList(
    img.encodePng(img.Image(width: 20, height: 28)),
  );

  @override
  Future<InvoiceImageResult> render(
    Invoice invoice, {
    DocumentSettings? settings,
    DocumentImageFormat? imageFormat,
    InvoiceOutputFormat output = InvoiceOutputFormat.png,
    int? jpgQuality,
  }) async =>
      InvoiceImageResult(
        pages: [_png],
        format: imageFormat ?? DocumentImageFormat.a4,
        forcedA4: false,
      );
}

Widget _app(Widget home) => MaterialApp(
      key: UniqueKey(),
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light,
      home: home,
    );

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(520, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _tapAsync(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pump(const Duration(milliseconds: 80));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
  await _settle(tester);
}

Future<void> _seedEmpty(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({'products': _productsJson});
  HistoryService.resetCacheForTests();
  ClientService.instance.resetForTests();
  PaymentSettingsService.instance.resetForTests();
  await tester.runAsync(() async {
    InvoiceRepository().resetForTests();
    await InvoiceRepository().load();
    await InvoiceRepository().replaceAll([
      _invoice(
        'inv-rappel-123456',
        client: 'Moussa Diallo',
        price: 2500,
        payments: const [],
      ),
    ]);
    await ClientService.instance.load();
    await ClientService.instance.saveInfo('Moussa Diallo',
        phone: '76 000 00 00');
    await PaymentSettingsService.instance.loadSettings();
    await HistoryService().getClientNames();
  });
}

Future<void> _seedSpecial(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({'products': _productsJson});
  HistoryService.resetCacheForTests();
  ClientService.instance.resetForTests();
  PaymentSettingsService.instance.resetForTests();
  await tester.runAsync(() async {
    InvoiceRepository().resetForTests();
    await InvoiceRepository().load();
    await InvoiceRepository().replaceAll([
      _invoice(
        'inv-past-111111',
        client: 'Awa Ndiaye',
        price: 1400,
        payments: const [],
        createdAt: DateTime(2026, 10, 5, 9),
      ),
    ]);
    await ClientService.instance.load();
    await ClientService.instance
        .saveInfo('Awa Ndiaye', phone: '77 123 45 67');
    await ClientService.instance
        .setSpecialPrice('Awa Ndiaye', 'Riz parfumé', 1200);
    await PaymentSettingsService.instance.loadSettings();
    await HistoryService().getClientNames();
  });
}

Future<void> _pumpNewInvoice(WidgetTester tester) async {
  await tester.pumpWidget(
    _app(NewInvoiceScreen(onInvoiceCreated: () {})),
  );
  await _settle(tester, frames: 8);
}

Future<void> _enterClient(WidgetTester tester, String name) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Nom du client (optionnel)'),
    name,
  );
  await _settle(tester, frames: 4);
}

Future<void> _addItem(
  WidgetTester tester, {
  required String product,
  required String quantity,
  String? price,
}) async {
  await tester.tap(find.byTooltip('Ajouter un article').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Appuyez pour choisir un produit'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(ProductGridSheet),
      matching: find.text(product),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(
    find.widgetWithText(TextField, 'Quantité *'),
    quantity,
  );
  if (price != null) {
    await tester.enterText(
      find.widgetWithText(TextField, 'Prix unitaire (FCFA)'),
      price,
    );
  }
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ajouter l\'article'));
  await tester.pumpAndSettle();
}

Future<void> _finalize(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Finaliser'));
  await tester.pump();
  await _tapAsync(tester, find.text('Finaliser'));
}

Future<void> _pumpHistory(WidgetTester tester) async {
  await tester.pumpWidget(_app(HistoryScreen(onInvoiceUpdated: () {})));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  for (final edition in [Edition.admin, Edition.client]) {
    group('Recette finale — ${edition.name}', () {
      testWidgets(
          'acompte → historique → détail → solde → PDF PAYÉE → dettes → '
          'fiche client → rappel WhatsApp', (tester) async {
        Edition.debugOverride = edition;
        addTearDown(Edition.resetOverride);
        _tallView(tester);
        await _seedEmpty(tester);

        // --- Création sans paiement initial (non suivie) ---
        await _pumpNewInvoice(tester);
        await _enterClient(tester, 'Awa Ndiaye');
        await _addItem(
          tester,
          product: 'Riz parfumé',
          quantity: '1',
          price: '4900',
        );
        await _finalize(tester);

        final created = InvoiceRepository()
            .invoices
            .firstWhere((inv) => inv.clientName == 'Awa Ndiaye');
        expect(created.payableTotal, 4900);
        expect(created.isPaymentTracked, isFalse);
        expect(created.payments, isNull);

        // --- Suivi du paiement APRÈS création, depuis le détail ---
        await _pumpHistory(tester);
        expect(find.textContaining('Awa Ndiaye'), findsWidgets);
        await tester.tap(find.textContaining('Awa Ndiaye').first);
        await _settle(tester);
        expect(find.text('Détails'), findsOneWidget);
        await tester.ensureVisible(find.text('Suivre le paiement'));
        await _tapAsync(tester, find.text('Suivre le paiement'));
        expect(
          InvoiceRepository()
              .invoices
              .firstWhere((inv) => inv.clientName == 'Awa Ndiaye')
              .isPaymentTracked,
          isTrue,
        );
        await tester.scrollUntilVisible(find.text('Encaisser'), 200);
        await tester.tap(find.text('Encaisser'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Montant (FCFA)'),
          '1900',
        );
        await tester.pump();
        await _tapAsync(tester, find.text('Enregistrer le paiement'));

        final partial = InvoiceRepository()
            .invoices
            .firstWhere((inv) => inv.clientName == 'Awa Ndiaye');
        expect(partial.payments!.single.amount, 1900);
        expect(partial.paymentStatus, PaymentStatus.partial);
        expect(partial.balance, 3000);

        // --- Historique : badge Acompte et reste 3 000 ---
        await _pumpHistory(tester);
        expect(find.textContaining('Acompte'), findsWidgets);
        expect(find.textContaining(formatCurrency(3000)), findsWidgets);

        // --- Dettes avant encaissement : Awa présente (3 000) ---
        await tester.pumpWidget(_app(DebtsScreen(
          contactLauncher: ContactLauncher(opener: (_) async => true),
        )));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await _settle(tester);
        expect(find.text('Total à encaisser'), findsOneWidget);
        expect(find.text('Awa Ndiaye'), findsOneWidget);
        expect(find.textContaining(formatCurrency(3000)), findsWidgets);
        expect(find.text('Moussa Diallo'), findsOneWidget);

        // --- Détail depuis l'Historique ---
        await _pumpHistory(tester);
        await tester.tap(find.textContaining('Awa Ndiaye').first);
        await _settle(tester);
        expect(find.text('Détails'), findsOneWidget);
        expect(find.textContaining('Reste : '), findsOneWidget);

        // --- Encaissement du reste (Solder : 3 000 prérempli) ---
        await tester.ensureVisible(find.text('Solder'));
        await tester.pump();
        await tester.tap(find.text('Solder'));
        await tester.pumpAndSettle();
        final amountField = find.widgetWithText(TextField, 'Montant (FCFA)');
        expect(amountField, findsOneWidget);
        expect(tester.widget<TextField>(amountField).controller!.text, '3000');
        await _tapAsync(tester, find.text('Enregistrer le paiement'));

        final paid = InvoiceRepository()
            .invoices
            .firstWhere((inv) => inv.clientName == 'Awa Ndiaye');
        expect(paid.paidTotal, 4900);
        expect(paid.balance, 0);
        expect(paid.paymentStatus, PaymentStatus.paid);
        expect(find.textContaining('Payé : '), findsOneWidget);
        expect(find.textContaining('Reste : '), findsOneWidget);

        // --- Tampon PAYÉE sur le PDF ---
        late Uint8List withStamp;
        late Uint8List withoutStamp;
        await tester.runAsync(() async {
          const builder = InvoicePdfBuilder();
          withStamp = await builder.build(
            paid,
            settings: const DocumentSettings(showPaidStamp: true),
            compress: false,
          );
          withoutStamp = await builder.build(
            paid,
            settings: const DocumentSettings(showPaidStamp: false),
            compress: false,
          );
        });
        expect(String.fromCharCodes(withStamp.take(5)), '%PDF-');
        expect(String.fromCharCodes(withoutStamp.take(5)), '%PDF-');
        expect(withStamp, isNot(equals(withoutStamp)));

        // --- Dettes mises à jour + rappel WhatsApp ---
        final uris = <Uri>[];
        final launcher = ContactLauncher(
          opener: (uri) async {
            uris.add(uri);
            return true;
          },
        );
        await tester.pumpWidget(_app(DebtsScreen(contactLauncher: launcher)));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await _settle(tester);
        // Awa est soldée : elle disparaît des dettes, Moussa reste.
        expect(find.text('Total à encaisser'), findsOneWidget);
        expect(find.text('Awa Ndiaye'), findsNothing);
        expect(find.text('Moussa Diallo'), findsOneWidget);
        expect(find.textContaining(formatCurrency(2500)), findsWidgets);

        await tester.ensureVisible(find.text('Rappel WhatsApp'));
        await tester.tap(find.text('Rappel WhatsApp'));
        await tester.pumpAndSettle();
        expect(find.text('Rappel WhatsApp'), findsWidgets);
        expect(find.text('Envoyer sur WhatsApp'), findsOneWidget);
        expect(find.textContaining('Moussa Diallo'), findsWidgets);
        expect(find.textContaining('#123456'), findsWidgets);
        await _tapAsync(tester, find.text('Envoyer sur WhatsApp'));
        expect(uris, isNotEmpty);
        expect(uris.first.host, 'wa.me');
        expect(uris.first.path, '/221760000000');
        final message = uris.first.queryParameters['text']!;
        expect(message, contains('Moussa Diallo'));
        expect(message, contains('2 500 FCFA'));
        expect(message, contains('#123456'));

        // --- Fiche client : total dépensé 4 900 ---
        await tester.pumpWidget(_app(
          const ClientDetailScreen(clientName: 'Awa Ndiaye'),
        ));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await _settle(tester);
        expect(find.text('Total dépensé'), findsOneWidget);
        expect(find.text(formatCurrency(4900)), findsWidgets);
        expect(find.text('Solde dû'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester, frames: 4);
      });

      testWidgets(
          'prix spécial prioritaire → badge prix à confirmer → bandeau au '
          'partage', (tester) async {
        Edition.debugOverride = edition;
        addTearDown(Edition.resetOverride);
        _tallView(tester);
        await _seedSpecial(tester);

        // --- Suggestion prioritaire : prix spécial 1 200 ---
        await _pumpNewInvoice(tester);
        await _enterClient(tester, 'Awa Ndiaye');
        await tester.tap(find.byTooltip('Ajouter un article').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Appuyez pour choisir un produit'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(ProductGridSheet),
            matching: find.text('Riz parfumé'),
          ),
        );
        await tester.pumpAndSettle();
        final priceField =
            find.widgetWithText(TextField, 'Prix unitaire (FCFA)');
        expect(tester.widget<TextField>(priceField).controller!.text, '1200');
        expect(find.text('Prix spécial'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Quantité *'),
          '1',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ajouter l\'article'));
        await tester.pumpAndSettle();

        // --- Second article sans prix : 1 FCFA, badge « Prix à confirmer » ---
        await _addItem(
          tester,
          product: 'Sucre',
          quantity: '1',
          price: '',
        );
        expect(find.text('Prix à confirmer'), findsWidgets);
        expect(find.textContaining('1 prix à confirmer'), findsOneWidget);
        await _finalize(tester);

        final created = InvoiceRepository()
            .invoices
            .firstWhere((inv) => inv.clientName == 'Awa Ndiaye' &&
                inv.items.any((item) => item.isProvisional));
        expect(created.items, hasLength(2));
        expect(
          created.items.firstWhere((i) => i.name == 'Riz parfumé').unitPrice,
          1200,
        );
        expect(
          created.items.firstWhere((i) => i.name == 'Sucre').unitPrice,
          1,
        );
        expect(created.payableTotal, 1201);

        // Badge également lisible dans l'Historique.
        await _pumpHistory(tester);
        expect(find.textContaining('1 prix à confirmer'), findsOneWidget);

        // --- Bandeau au partage ---
        await tester.pumpWidget(_app(
          ShareInvoiceScreen(
            invoice: created,
            imageService: _StubRenderer(),
            settingsLoader: () async => DocumentSettings.defaultsFor(edition),
          ),
        ));
        await _settle(tester);
        expect(
          find.textContaining('1 prix à confirmer dans cette facture.'),
          findsOneWidget,
        );
        expect(find.text('Modifier'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester, frames: 4);
      });
    });
  }
}
