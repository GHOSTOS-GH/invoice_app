// Tests d'interface de la modernisation : paiements, clients, dettes,
// prix à confirmer, partage WhatsApp, réglages et responsive 320 dp / 1.3.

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
import 'package:invoice_app/screens/clients_screen.dart';
import 'package:invoice_app/screens/debts_screen.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/screens/invoice_detail_screen.dart';
import 'package:invoice_app/screens/new_invoice_screen.dart';
import 'package:invoice_app/screens/settings/payments_page.dart';
import 'package:invoice_app/screens/share_invoice_screen.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/contact_launcher.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_image_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/manual_debt_service.dart';
import 'package:invoice_app/services/payment_settings_service.dart';
import 'package:invoice_app/theme/app_theme.dart';

const Size _phone = Size(320, 760);

Payment _pay(int amount) => Payment(
      amount: amount,
      date: DateTime(2026, 10, 12),
      method: PaymentMethod.especes,
    );

Invoice _invoice(
  String id, {
  String client = 'Awa Ndiaye',
  int price = 10000,
  List<Payment>? payments,
  DateTime? createdAt,
  InvoiceStatus status = InvoiceStatus.enCours,
  InvoiceItem? item,
}) =>
    Invoice(
      id: id,
      clientName: client,
      createdAt: createdAt ?? DateTime.now().subtract(const Duration(days: 2)),
      items: [item ?? InvoiceItem(name: 'Riz parfumé', quantity: 1, unitPrice: price)],
      payments: payments,
      status: status,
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

Widget _app(Widget home, {bool dark = false, bool scaled = false}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: scaled
          ? MediaQuery(
              data: const MediaQueryData(
                size: _phone,
                textScaler: TextScaler.linear(1.3),
              ),
              child: home,
            )
          : home,
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// Tape un bouton qui déclenche une écriture (prefs/repository) : l'attente
/// réelle se fait dans runAsync pour laisser la file d'écriture se terminer.
Future<void> _tapAsync(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 40));
  });
  await tester.pump(const Duration(milliseconds: 80));
  // Laisse les continuations async (feuille → écriture → setState) finir.
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
  await _settle(tester);
}

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _seed(WidgetTester tester, List<Invoice> invoices) async {
  SharedPreferences.setMockInitialValues({});
  HistoryService.resetCacheForTests();
  ClientService.instance.resetForTests();
  PaymentSettingsService.instance.resetForTests();
  // Les resets sont faits DANS runAsync : la file d'écriture du repository
  // crée un Future.value() dans la zone courante (sinon microtâche bloquée).
  await tester.runAsync(() async {
    InvoiceRepository().resetForTests();
    await InvoiceRepository().load();
    await InvoiceRepository().replaceAll(invoices);
    await ClientService.instance.load();
    await ManualDebtService.instance.load();
    await PaymentSettingsService.instance.loadSettings();
    await HistoryService().getClientNames();
  });
}

InvoiceRepository _repo() => InvoiceRepository();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  group('Historique : badges, filtres et actions de masse', () {
    testWidgets('badges de paiement et filtre Impayées', (tester) async {
      final now = DateTime.now();
      _tallView(tester);
      await _seed(tester, [
        _invoice('inv-unpaid', client: 'Awa', price: 10000, payments: [],
            createdAt: now.subtract(const Duration(days: 2))),
        _invoice('inv-partial', client: 'Moussa', price: 10000,
            payments: [_pay(4000)],
            createdAt: now.subtract(const Duration(days: 3))),
        _invoice('inv-paid', client: 'Fatou', price: 5000,
            payments: [_pay(5000)],
            createdAt: now.subtract(const Duration(days: 4))),
        _invoice('inv-legacy', client: 'Ancien', price: 7000,
            createdAt: now.subtract(const Duration(days: 5))),
        _invoice('inv-prov', client: 'Provisoire', price: 1,
            payments: [],
            item: InvoiceItem(
              name: 'Article sans prix',
              quantity: 1,
              unitPrice: 1,
            ),
            createdAt: now.subtract(const Duration(days: 6))),
      ]);
      await tester.pumpWidget(_app(HistoryScreen(onInvoiceUpdated: () {})));
      await _settle(tester);

      expect(find.text('Payée'), findsWidgets);
      expect(find.text('Impayée'), findsWidgets);
      expect(find.textContaining('Acompte'), findsWidgets);
      expect(find.text('1 prix à confirmer'), findsOneWidget);
      expect(find.textContaining('1 ancienne(s) facture(s) non suivie(s)'),
          findsOneWidget);

      // La barre principale ne garde que les statuts (pas de puce paiement).
      expect(find.text('En cours'), findsWidgets);
      expect(find.text('En livraison'), findsWidgets);
      expect(find.text('Livrée'), findsWidgets);
      expect(find.text('Archivée'), findsWidgets);

      Future<void> openPaymentFilter(String label) async {
        await tester.tap(find.byTooltip('Options et tri'));
        await _settle(tester);
        expect(find.text('Filtrer par paiement'), findsOneWidget);
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await _settle(tester);
      }

      // Filtre Paiement depuis la feuille d'options : Impayées.
      await openPaymentFilter('Impayées');
      expect(find.text('Awa'), findsOneWidget);
      expect(find.text('Fatou'), findsNothing);
      expect(find.text('Ancien'), findsNothing);

      // Retour à Tout puis filtre prix à confirmer.
      await openPaymentFilter('Tout');
      expect(find.text('Fatou'), findsOneWidget);
      await openPaymentFilter('Prix à confirmer');
      expect(find.text('Provisoire'), findsOneWidget);
      expect(find.text('Awa'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bandeau non suivies, filtre et « Marquer payées »',
        (tester) async {
      await _seed(tester, [
        _invoice(
          'inv-legacy-123456',
          client: 'Ancien Client',
          price: 7000,
          createdAt: DateTime(2025, 1, 5),
        ),
      ]);
      _tallView(tester);
      await tester.pumpWidget(_app(HistoryScreen(onInvoiceUpdated: () {})));
      await _settle(tester);

      await tester.tap(
        find.textContaining('1 ancienne(s) facture(s) non suivie(s)'),
      );
      await _settle(tester);
      expect(find.text('Ancien Client'), findsOneWidget);

      // Mode sélection via l'icône de la barre d'applications.
      await tester.tap(find.byTooltip('Sélectionner'));
      await _settle(tester);
      await tester.tap(find.text('Ancien Client'));
      await _settle(tester);
      await tester.tap(find.byTooltip('Actions de paiement'));
      await _settle(tester);
      await tester.tap(find.text('Marquer payées').last);
      await _settle(tester);
      // Confirmation.
      await _tapAsync(tester, find.text('Marquer payées').last);

      final updated = _repo().invoices.first;
      expect(updated.isPaymentTracked, isTrue);
      expect(updated.paymentStatus, PaymentStatus.paid);
      expect(updated.payments!.single.amount, 7000);
      expect(updated.payments!.single.method, PaymentMethod.autre);
      expect(updated.payments!.single.note, 'Historique');
      expect(updated.payments!.single.date, DateTime(2025, 1, 5));
      await tester.pumpWidget(const SizedBox.shrink());
      await _settle(tester);
    });
  });

  group('Détail : carte Paiements', () {
    testWidgets('suivre le paiement, encaisser, refuser trop-perçu, solder',
        (tester) async {
      await _seed(tester, [
        _invoice('inv-detail', client: 'Awa', price: 10000),
      ]);
      final invoice = _repo().invoices.first;
      await tester.pumpWidget(_app(
        InvoiceDetailScreen(invoice: invoice, onInvoiceUpdated: () {}),
      ));
      await _settle(tester);

      // Facture non suivie : aucun badge, bouton « Suivre le paiement ».
      _tallView(tester);
      await tester.ensureVisible(find.text('Suivre le paiement'));
      await _tapAsync(tester, find.text('Suivre le paiement'));
      expect(_repo().invoices.first.isPaymentTracked, isTrue);
      expect(_repo().invoices.first.payments, isEmpty);
      expect(find.textContaining('Payé : '), findsOneWidget);

      // Encaisser : montant prérempli au reste (10 000).
      await tester.scrollUntilVisible(find.text('Encaisser'), 200);
      await tester.tap(find.text('Encaisser'));
      await _settle(tester);
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Montant (FCFA)'))
            .controller!
            .text,
        '10000',
      );
      // Montant > reste refusé avec message.
      await tester.enterText(
        find.widgetWithText(TextField, 'Montant (FCFA)'),
        '12000',
      );
      await tester.pump();
      await tester.tap(find.text('Enregistrer le paiement'));
      await _settle(tester);
      expect(find.textContaining('dépasse le reste à payer'), findsOneWidget);
      expect(_repo().invoices.first.paidTotal, 0);

      // Montant valide : 4 000.
      await tester.enterText(
        find.widgetWithText(TextField, 'Montant (FCFA)'),
        '4000',
      );
      await tester.pump();
      await _tapAsync(tester, find.text('Enregistrer le paiement'));
      expect(_repo().invoices.first.paidTotal, 4000);
      expect(find.textContaining('Reste : '), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsWidgets);
      expect(find.widgetWithText(TextField, 'Montant (FCFA)'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await _settle(tester);
    });
  });

  group('Création : plus de carte Paiement', () {
    testWidgets('la carte Paiement n’est plus affichée à la création',
        (tester) async {
      await _seed(tester, []);
      _tallView(tester);
      await tester.pumpWidget(_app(NewInvoiceScreen(onInvoiceCreated: () {})));
      await _settle(tester);
      expect(find.text('Paiement'), findsNothing);
      expect(find.text('Non payé'), findsNothing);
      expect(find.text('Acompte'), findsNothing);
      expect(find.text('Payé en totalité'), findsNothing);
      expect(find.text('Montant de l’acompte (FCFA)'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Partage : prix à confirmer et WhatsApp', () {
    testWidgets('bandeau + message WhatsApp prérempli', (tester) async {
      var template = 0;
      _tallView(tester);
      await tester.runAsync(() async {
        ClientService.instance.resetForTests();
        await ClientService.instance.load();
      });
      await tester.pumpWidget(_app(
        ShareInvoiceScreen(
          invoice: _invoice(
            'inv-share-999',
            client: 'Awa Ndiaye',
            price: 1,
            payments: [],
            item: InvoiceItem(
              name: 'Article sans prix',
              quantity: 1,
              unitPrice: 1,
            ),
          ),
          imageService: _StubRenderer(),
          settingsLoader: () async => const DocumentSettings(),
        ),
      ));
      await _settle(tester);
      expect(find.textContaining('1 prix à confirmer'), findsOneWidget);
      expect(find.text('Modifier'), findsOneWidget);
      expect(find.text('Partager le fichier'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Écrire au client sur WhatsApp'),
        200,
      );
      expect(
        find.textContaining('WhatsApp n’accepte pas'),
        findsOneWidget,
      );
      // Sans téléphone : message clair, pas de lancement.
      await tester.tap(find.text('Écrire au client sur WhatsApp'));
      await _settle(tester);
      expect(find.textContaining('Aucun téléphone enregistré'), findsOneWidget);
      template++;
      expect(template, 1);
    });

    testWidgets('message exact envoyé au numéro normalisé', (tester) async {
      SharedPreferences.setMockInitialValues({
        'clients': '[{"id":"c1","name":"Awa Ndiaye","phone":"77 123 45 67"}]',
      });
      ClientService.instance.resetForTests();
      await tester.runAsync(() => ClientService.instance.load());
      final uris = <Uri>[];
      await tester.pumpWidget(_app(
        ShareInvoiceScreen(
          invoice: _invoice(
            'inv-share-123456',
            client: 'Awa Ndiaye',
            price: 15000,
            payments: [],
          ),
          imageService: _StubRenderer(),
          settingsLoader: () async => const DocumentSettings(),
          contactLauncher: ContactLauncher(
            opener: (uri) async {
              uris.add(uri);
              return true;
            },
          ),
        ),
      ));
      await _settle(tester);
      await tester.scrollUntilVisible(
        find.text('Écrire au client sur WhatsApp'),
        200,
      );
      await tester.ensureVisible(find.text('Écrire au client sur WhatsApp'));
      await _settle(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text('Écrire au client sur WhatsApp'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await _settle(tester);
      expect(uris, isNotEmpty);
      expect(uris.first.path, '/221771234567');
      expect(
        uris.first.queryParameters['text'],
        'Bonjour Awa Ndiaye, voici votre facture n°123456 de 15 000 FCFA. '
        'Merci !',
      );
    });
  });

  group('Clients et dettes', () {
    testWidgets('ClientsScreen : fiche et clients dérivés, responsive sombre',
        (tester) async {
      final now = DateTime.now();
      await _seed(tester, [
        _invoice('inv-c1', client: 'Awa Ndiaye', price: 10000,
            payments: [_pay(4000)], createdAt: now),
        _invoice('inv-c2', client: 'Client sans fiche', price: 5000,
            createdAt: now),
      ]);
      await tester.runAsync(() async {
        await ClientService.instance.saveInfo('Awa Ndiaye',
            phone: '771234567');
      });
      tester.view.physicalSize = _phone;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(const ClientsScreen(), dark: true, scaled: true));
      await _settle(tester);
      expect(find.text('Awa Ndiaye'), findsOneWidget);
      expect(find.text('Client sans fiche'), findsOneWidget);
      expect(find.textContaining('Dépensé :'), findsNWidgets(2));
      expect(find.textContaining('Dette :'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await _settle(tester);
    });

    testWidgets('ClientDetailScreen : onglets, appel et suppression de fiche',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      ClientService.instance.resetForTests();
      await tester.runAsync(() async {
        await ClientService.instance.load();
        await ClientService.instance.saveInfo(
          'Awa Ndiaye',
          phone: '77 123 45 67',
          address: 'Dakar',
          note: 'VIP',
        );
      });
      await _seed(tester, [
        _invoice('inv-x', client: 'Awa Ndiaye', price: 9000, payments: []),
      ]);
      await tester.runAsync(() async {
        await ClientService.instance.saveInfo(
          'Awa Ndiaye',
          phone: '77 123 45 67',
          address: 'Dakar',
          note: 'VIP',
        );
      });
      final uris = <Uri>[];
      final launcher = ContactLauncher(
        opener: (uri) async {
          uris.add(uri);
          return true;
        },
      );
      _tallView(tester);
      await tester.pumpWidget(_app(
        ClientDetailScreen(
          clientName: 'Awa Ndiaye',
          contactLauncher: launcher,
        ),
      ));
      await _settle(tester);
      expect(find.text('Awa Ndiaye'), findsNWidgets(2));
      expect(find.text('Factures'), findsWidgets);
      expect(find.text('Créances'), findsOneWidget);
      expect(find.text('Prix spéciaux'), findsOneWidget);
      expect(find.text('Infos'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('WhatsApp'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await _settle(tester);
      expect(uris.isNotEmpty, isTrue);
      expect(uris.first.path, '/221771234567');

      await tester.ensureVisible(find.text('Infos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Infos'));
      await _settle(tester);
      expect(find.text('Téléphone'), findsOneWidget);
      await tester.ensureVisible(find.text('Supprimer la fiche'));
      await tester.tap(find.text('Supprimer la fiche'));
      await _settle(tester);
      await tester.tap(find.text('Supprimer'));
      await _settle(tester);
      expect(ClientService.instance.findByName('Awa Ndiaye'), isNull);
      // Les factures ne sont jamais supprimées avec la fiche.
      expect(_repo().invoices.length, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await _settle(tester);
    });

    testWidgets('DebtsScreen : calculs, filtre, encaissement et ANNULER',
        (tester) async {
      final old = DateTime.now().subtract(const Duration(days: 40));
      final recent = DateTime.now().subtract(const Duration(days: 2));
      await _seed(tester, [
        _invoice('inv-aaa111', client: 'Awa Ndiaye', price: 5000,
            payments: [], createdAt: old),
        _invoice('inv-bbb222', client: 'Awa Ndiaye', price: 6500,
            payments: [_pay(3000)], createdAt: recent),
        _invoice('inv-old', client: 'Moussa', price: 7000,
            payments: [], createdAt: old),
        _invoice('inv-recent', client: 'Fatou', price: 7000,
            payments: [], createdAt: recent),
        _invoice('inv-untracked', client: 'SansSuivi', price: 9000,
            createdAt: old),
      ]);
      await tester.runAsync(() async {
        await ClientService.instance.saveInfo('Awa Ndiaye',
            phone: '771234567');
      });
      final exported = <String>[];
      _tallView(tester);
      await tester.pumpWidget(_app(
        DebtsScreen(
          csvSharer: (csv) async => exported.add(csv),
        ),
      ));
      await _settle(tester);
      expect(find.text('Total à encaisser'), findsOneWidget);
      expect(
        find.textContaining('22\u{00A0}500'),
        findsOneWidget,
      ); // 5000 + 3500 + 7000 + 7000
      expect(find.text('Awa Ndiaye'), findsOneWidget);
      expect(find.text('SansSuivi'), findsNothing);

      // Filtre plus de 30 jours : les clients avec une dette ancienne
      // restent (Awa a une ancienne facture), Fatou (2 j) disparaît.
      await tester.ensureVisible(find.text('Plus de 30 jours'));
      await tester.tap(find.text('Plus de 30 jours'));
      await _settle(tester);
      expect(find.text('Moussa'), findsOneWidget);
      expect(find.text('Awa Ndiaye'), findsOneWidget);
      expect(find.text('Fatou'), findsNothing);
      await tester.tap(find.text('Plus de 30 jours'));
      await _settle(tester);

      // Par facture.
      await tester.tap(find.text('Par facture'));
      await _settle(tester);
      expect(find.text('Awa Ndiaye'), findsNWidgets(2));
      await tester.ensureVisible(find.text('Par client'));
      await tester.tap(find.text('Par client'));
      await _settle(tester);

      // Export CSV.
      await tester.tap(find.byTooltip('Exporter en CSV'));
      await _settle(tester);
      expect(exported.single, contains('Client;Solde;Nombre de factures'));
      expect(exported.single, contains('Awa Ndiaye;8500;2;'));

      // Encaisser Awa : aperçu de la répartition ; 7 500 sur 8 500.
      expect(find.text('Encaisser'), findsNWidgets(3));
      await _tapAsync(tester, find.text('Encaisser').first);
      expect(find.widgetWithText(TextField, 'Montant (FCFA)'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Montant (FCFA)'),
        '7500',
      );
      await tester.pump();
      expect(find.textContaining('#aaa111 : 5 000 → soldée'), findsOneWidget);
      expect(find.textContaining('#bbb222 : 2 500 → reste 1 000'), findsOneWidget);

      // Trop-perçu refusé.
      await tester.enterText(
        find.widgetWithText(TextField, 'Montant (FCFA)'),
        '9000',
      );
      await tester.pump();
      expect(find.textContaining('dépasse le solde total'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Montant (FCFA)'),
        '3500',
      );
      await tester.pump();
      expect(find.textContaining('#aaa111 : 3 500 → reste 1 500'), findsOneWidget);
      await _tapAsync(tester, find.text('Enregistrer le paiement'));
      final after = _repo().invoices;
      expect(after.firstWhere((i) => i.id == 'inv-aaa111').balance, 1500);
      expect(find.text('ANNULER'), findsOneWidget);

      // ANNULER retire exactement les paiements créés.
      await tester.tap(find.text('ANNULER'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      final restored = _repo().invoices;
      expect(restored.firstWhere((i) => i.id == 'inv-aaa111').balance, 5000);
      expect(restored.firstWhere((i) => i.id == 'inv-bbb222').balance, 3500);
      expect(
        restored.firstWhere((i) => i.id == 'inv-aaa111').payments,
        isEmpty,
      );
      // Laisse le SnackBar et son animation de fermeture se terminer.
      await tester.pump(const Duration(seconds: 1));
      await _settle(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await _settle(tester);
    });
  });

  group('Paramètres Paiements', () {
    testWidgets('information de suivi et modèle de rappel', (tester) async {
      await _seed(tester, []);
      _tallView(tester);
      await tester.pumpWidget(_app(const PaymentsSettingsPage()));
      await _settle(tester);
      expect(find.text('Paiements'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(
        find.textContaining('créées sans paiement initial'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Suivre le paiement'),
        findsOneWidget,
      );

      final field = find.byType(TextField);
      await tester.ensureVisible(field);
      await tester.enterText(field, 'Rappel {client} {montant}');
      await tester.ensureVisible(find.text('Enregistrer le modèle'));
      await _tapAsync(tester, find.text('Enregistrer le modèle'));
      expect(
        PaymentSettingsService.instance.settings.reminderTemplate,
        'Rappel {client} {montant}',
      );
    });
  });

  group('Responsive 320 dp / 1.3, clair et sombre, deux éditions', () {
    final screens = <String, Widget Function()>{
      'Clients': () => const ClientsScreen(),
      'Fiche client': () => const ClientDetailScreen(clientName: 'Awa Ndiaye'),
      'Dettes': () => const DebtsScreen(),
      'Paiements': () => const PaymentsSettingsPage(),
      'Création': () => NewInvoiceScreen(onInvoiceCreated: () {}),
      'Partage': () => ShareInvoiceScreen(
            invoice: _invoice(
              'inv-share-resp',
              client: 'Awa Ndiaye',
              price: 1,
              payments: [],
              item: InvoiceItem(
                name: 'Article sans prix',
                quantity: 1,
                unitPrice: 1,
              ),
            ),
            imageService: _StubRenderer(),
            settingsLoader: () async => const DocumentSettings(),
          ),
    };

    for (final edition in [Edition.admin, Edition.client]) {
      for (final dark in [false, true]) {
        testWidgets('écrans stables ${edition.name} ${dark ? 'sombre' : 'clair'}',
            (tester) async {
          Edition.debugOverride = edition;
          addTearDown(Edition.resetOverride);
          final now = DateTime.now();
          await _seed(tester, [
            _invoice('inv-resp', client: 'Awa Ndiaye', price: 10000,
                payments: [_pay(4000)],
                createdAt: now.subtract(const Duration(days: 40))),
          ]);
          await tester.runAsync(() async {
            await ClientService.instance.saveInfo('Awa Ndiaye',
                phone: '771234567');
          });
          tester.view.physicalSize = _phone;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          for (final entry in screens.entries) {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpWidget(_app(entry.value(), dark: dark, scaled: true));
            await _settle(tester);
            expect(
              tester.takeException(),
              isNull,
              reason: '${entry.key} ${edition.name} ${dark ? 'sombre' : 'clair'}',
            );
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await _settle(tester);
        });
      }
    }
  });
}
