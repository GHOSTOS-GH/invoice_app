// Tests d'interface des lots 1 à 8 de la vague d'ajustements :
// confirmation de glissement, héros hebdomadaire, barre flottante,
// unités, création sans paiement et filtres de paiement dans la feuille.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/main.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/screens/home_screen.dart';
import 'package:invoice_app/screens/new_invoice_screen.dart';
import 'package:invoice_app/screens/settings/payments_page.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/manual_debt_service.dart';
import 'package:invoice_app/services/payment_settings_service.dart';
import 'package:invoice_app/services/product_service.dart';
import 'package:invoice_app/services/storage_service.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/utils/formatters.dart';
import 'package:invoice_app/widgets/floating_pill_nav.dart';
import 'package:invoice_app/widgets/invoice_compact_card.dart';

Invoice _invoice(
  String id, {
  String client = 'Awa Ndiaye',
  int price = 3000,
  DateTime? createdAt,
  InvoiceStatus status = InvoiceStatus.enCours,
  List<InvoiceItem>? items,
  List<Payment>? payments,
}) =>
    Invoice(
      id: id,
      clientName: client,
      createdAt: createdAt ?? DateTime.now(),
      status: status,
      items: items ??
          [InvoiceItem(name: 'Article', quantity: 1, unitPrice: price)],
      payments: payments,
    );

Widget _app(
  Widget home, {
  bool scaled = false,
}) {
  Widget child = home;
  if (scaled) {
    child = MediaQuery(
      data: const MediaQueryData(
        size: Size(320, 760),
        textScaler: TextScaler.linear(1.3),
      ),
      child: home,
    );
  }
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('fr', 'FR'),
    supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: AppTheme.light,
    home: child,
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _tapAsync(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 40));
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

Future<void> _seed(WidgetTester tester, List<Invoice> invoices) async {
  SharedPreferences.setMockInitialValues({});
  HistoryService.resetCacheForTests();
  ClientService.instance.resetForTests();
  PaymentSettingsService.instance.resetForTests();
  await tester.runAsync(() async {
    InvoiceRepository().resetForTests();
    await InvoiceRepository().load();
    await InvoiceRepository().replaceAll(invoices);
    await ClientService.instance.load();
    await ManualDebtService.instance.clearForTests();
    await ManualDebtService.instance.load();
    await PaymentSettingsService.instance.loadSettings();
    await DocumentSettingsService.instance.loadSettings();
    await ProductService().loadProducts();
    await StorageService().clearDraft();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Lot 2 : confirmation du glissement', () {
    testWidgets('Annuler et toucher extérieur n’appliquent rien, retour aussi',
        (tester) async {
      await _seed(tester, [
        _invoice(
          'inv-swipe',
          client: 'Awa Ndiaye',
          price: 4500,
          createdAt: DateTime(2026, 12, 10),
          status: InvoiceStatus.livree,
        ),
      ]);
      tester.view.physicalSize = const Size(500, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(HistoryScreen(onInvoiceUpdated: () {})));
      await _settle(tester);

      final card = find.byKey(const Key('swipe_inv-swipe'));
      await tester.drag(card, const Offset(-500, 0));
      await tester.pumpAndSettle();
      await _settle(tester);

      // Retour (livrée → en livraison), puis Annuler : aucun changement.
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text('Marquer cette facture comme en livraison ?'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Awa Ndiaye'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(formatCurrency(4500)),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      await _settle(tester);
      expect(
        InvoiceRepository().invoices.single.status,
        InvoiceStatus.livree,
      );

      // Toucher à l'extérieur = annuler.
      await tester.drag(card, const Offset(-500, 0));
      await tester.pumpAndSettle();
      await _settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await _settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        InvoiceRepository().invoices.single.status,
        InvoiceStatus.livree,
      );

      // Confirmer applique le retour.
      await tester.drag(card, const Offset(-500, 0));
      await tester.pumpAndSettle();
      await _settle(tester);
      await tester.tap(find.text('Confirmer'));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await _settle(tester);
      expect(
        InvoiceRepository().invoices.single.status,
        InvoiceStatus.enLivraison,
      );
    });
  });

  group('Lot 3 : héros « Cette semaine »', () {
    test('la semaine commence toujours un lundi', () {
      // Mercredi 23 décembre 2026 → lundi 21 décembre 2026.
      expect(mondayOfWeek(DateTime(2026, 12, 23, 15)), DateTime(2026, 12, 21));
      // Lundi reste le début de sa propre semaine.
      expect(mondayOfWeek(DateTime(2026, 12, 21)), DateTime(2026, 12, 21));
      // Dimanche appartient à la semaine du lundi précédent.
      expect(mondayOfWeek(DateTime(2026, 12, 27)), DateTime(2026, 12, 21));
      expect(formatWeekRange(DateTime(2026, 12, 21)), '21 – 27 déc.');
      expect(formatWeekRange(DateTime(2026, 11, 30)), '30 nov. – 6 déc.');
    });

    testWidgets('somme, nombre, variation et courbe sur deux semaines',
        (tester) async {
      final now = DateTime.now();
      final monday = mondayOfWeek(now);
      final previousMonday = monday.subtract(const Duration(days: 7));
      await _seed(tester, [
        _invoice(
          'cur-1',
          client: 'Client Semaine',
          price: 4000,
          createdAt: monday.add(const Duration(hours: 8)),
          payments: const [],
        ),
        _invoice(
          'cur-2',
          client: 'Client Semaine 2',
          price: 1000,
          createdAt: monday.add(const Duration(hours: 9)),
          payments: const [],
        ),
        _invoice(
          'prev-1',
          client: 'Client Semaine précédente',
          price: 2000,
          createdAt: previousMonday.add(const Duration(days: 2, hours: 8)),
        ),
      ]);
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(HomeScreen(
        onNewInvoice: () {},
        onOpenSettings: () {},
        onOpenHistory: (_) {},
      )));
      await _settle(tester);
      expect(find.text('Cette semaine'), findsOneWidget);
      expect(find.text(formatWeekRange(monday)), findsOneWidget);
      expect(find.text(formatCurrency(5000)), findsWidgets);
      expect(find.text('2 factures'), findsWidgets);
      // (5000 - 2000) / 2000 = +150 %.
      expect(find.textContaining('+150 % vs semaine précédente'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 dp / 1.3 : héros lisible sans débordement', (tester) async {
      final monday = mondayOfWeek(DateTime.now());
      await _seed(tester, [
        _invoice(
          'cur',
          price: 12000,
          createdAt: monday.add(const Duration(hours: 8)),
        ),
      ]);
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(
        HomeScreen(
          onNewInvoice: () {},
          onOpenSettings: () {},
          onOpenHistory: (_) {},
        ),
        scaled: true,
      ));
      await _settle(tester);
      expect(find.text('Cette semaine'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Lot 4 : barre flottante et contenu', () {
    testWidgets('le dernier élément reste au-dessus de la barre et la barre '
        'se rétracte puis réapparaît', (tester) async {
      final now = DateTime.now();
      await _seed(tester, [
        for (var i = 0; i < 12; i++)
          _invoice(
            'inv-$i',
            client: 'Client $i',
            price: 1000 + i * 100,
            createdAt: now.subtract(Duration(minutes: i)),
          ),
      ]);
      tester.view.physicalSize = const Size(420, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const MainScreen(edition: Edition.admin)));
      await _settle(tester);

      final list = find.byType(ListView).first;
      await tester.drag(list, const Offset(0, -1800));
      await tester.pumpAndSettle();
      await _settle(tester);

      final barRect = tester.getRect(find.byType(FloatingPillNav));
      final lastCard = find.byType(InvoiceCompactCard).last;
      expect(tester.getRect(lastCard).bottom, lessThanOrEqualTo(barRect.top));
      expect(tester.takeException(), isNull);

      // Revenir en haut pour avoir de la marge de défilement.
      await tester.drag(list, const Offset(0, 1200));
      await tester.pumpAndSettle();
      await _settle(tester);

      // Rétractation pendant un défilement vers le bas.
      final gesture = await tester.startGesture(tester.getCenter(list));
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      expect(
        tester.widget<FloatingPillNav>(find.byType(FloatingPillNav)).retracted,
        isTrue,
      );
      // Réapparition au défilement vers le haut.
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump();
      expect(
        tester.widget<FloatingPillNav>(find.byType(FloatingPillNav)).retracted,
        isFalse,
      );
      // Et à l'arrêt.
      await gesture.up();
      await tester.pumpAndSettle();
      await _settle(tester);
      expect(
        tester.widget<FloatingPillNav>(find.byType(FloatingPillNav)).retracted,
        isFalse,
      );
    });

    testWidgets('Réglages et Stats : dernier contenu au-dessus de la barre',
        (tester) async {
      final now = DateTime.now();
      await _seed(tester, [
        for (var i = 0; i < 12; i++)
          _invoice(
            'inv-$i',
            client: 'Client $i',
            price: 1000,
            createdAt: now.subtract(Duration(minutes: i)),
          ),
      ]);
      tester.view.physicalSize = const Size(420, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const MainScreen(edition: Edition.admin)));
      await _settle(tester);

      // Onglet Réglages.
      await tester.tap(find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.text('Réglages'),
      ));
      await _settle(tester);
      await tester.scrollUntilVisible(
        find.text('Montants en FCFA · Stockage local'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _settle(tester);
      final settingsBar = tester.getRect(find.byType(FloatingPillNav));
      final footer = find.text('Montants en FCFA · Stockage local');
      expect(tester.getRect(footer).bottom, lessThanOrEqualTo(settingsBar.top));

      // Onglet Stats.
      await tester.tap(find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.text('Stats'),
      ));
      await _settle(tester);
      await tester.scrollUntilVisible(
        find.text('Voir les dettes'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _settle(tester);
      final statsBar = tester.getRect(find.byType(FloatingPillNav));
      final lastButton = find.text('Voir les dettes');
      expect(tester.getRect(lastButton).bottom, lessThanOrEqualTo(statsBar.top));
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 dp / 1.3 et deux éditions : barre stable', (tester) async {
      for (final edition in [Edition.admin, Edition.client]) {
        Edition.debugOverride = edition;
        await _seed(tester, [
          _invoice('inv-1', price: 2000),
        ]);
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _app(MainScreen(edition: edition), scaled: true),
        );
        await _settle(tester);
        expect(find.byType(FloatingPillNav), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester);
      }
      Edition.resetOverride();
    });
  });

  group('Lot 6 : unités sur la carte compacte', () {
    testWidgets('somme des quantités, singulier et pluriel, 320 dp / 1.3',
        (tester) async {
      final invoice = _invoice(
        'inv-units',
        items: [
          InvoiceItem(name: 'Riz', quantity: 2, unitPrice: 1000),
          InvoiceItem(name: 'Huile', quantity: 3, unitPrice: 1500),
        ],
      );
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: InvoiceCompactCard(invoice: invoice, onTap: () {}),
            ),
          ),
        ),
        scaled: true,
      ));
      await tester.pump();
      expect(find.text('5 unités'), findsOneWidget);
      expect(find.text('2 articles'), findsNothing);
      expect(tester.takeException(), isNull);

      final single = _invoice(
        'inv-one',
        items: [InvoiceItem(name: 'Riz', quantity: 1, unitPrice: 1000)],
      );
      await tester.pumpWidget(_app(
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: InvoiceCompactCard(invoice: single, onTap: () {}),
            ),
          ),
        ),
        scaled: true,
      ));
      await tester.pump();
      expect(find.text('1 unité'), findsOneWidget);
    });
  });

  group('Lot 7 : création sans paiement initial', () {
    Future<Invoice> createInvoice(
      WidgetTester tester, {
      required bool trackNewInvoices,
    }) async {
      SharedPreferences.setMockInitialValues({
        'payment_settings': '{"trackNewInvoices": $trackNewInvoices}',
      });
      PaymentSettingsService.instance.resetForTests();
      ClientService.instance.resetForTests();
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().load();
        await InvoiceRepository().replaceAll([]);
        await ClientService.instance.load();
        await PaymentSettingsService.instance.loadSettings();
        await StorageService().clearDraft();
        await DocumentSettingsService.instance.loadSettings();
      });
      tester.view.physicalSize = const Size(500, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(
        NewInvoiceScreen(
          initialInvoice: Invoice(
            id: 'seed',
            clientName: 'Awa Ndiaye',
            createdAt: DateTime.now(),
            items: [
              InvoiceItem(name: 'Riz', quantity: 2, unitPrice: 2500),
            ],
          ),
          onInvoiceCreated: () {},
        ),
      ));
      await _settle(tester);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await _settle(tester);
      expect(find.text('Riz'), findsOneWidget);
      expect(find.text('Paiement'), findsNothing);
      expect(find.text('Non payé'), findsNothing);
      expect(find.text('Acompte'), findsNothing);

      await tester.ensureVisible(find.text('Finaliser'));
      await tester.pump();
      await _tapAsync(tester, find.text('Finaliser'));
      final invoices = InvoiceRepository().invoices;
      expect(invoices, hasLength(1));
      return invoices.single;
    }

    testWidgets('facture finale non suivie quel que soit le réglage',
        (tester) async {
      final withTrue = await createInvoice(tester, trackNewInvoices: true);
      expect(PaymentSettingsService.instance.settings.trackNewInvoices, isTrue);
      expect(withTrue.payableTotal, 5000);
      expect(withTrue.isPaymentTracked, isFalse);
      expect(withTrue.payments, isNull);

      await tester.pumpWidget(_app(const PaymentsSettingsPage()));
      await _settle(tester);
      expect(find.textContaining('sans paiement initial'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);

      // Laisse expirer la snackbar de création avant le second scénario.
      await tester.pump(const Duration(seconds: 4));
      await _settle(tester);
      final withFalse = await createInvoice(tester, trackNewInvoices: false);
      expect(
        PaymentSettingsService.instance.settings.trackNewInvoices,
        isFalse,
      );
      expect(withFalse.isPaymentTracked, isFalse);
      expect(withFalse.payments, isNull);
    });
  });

  group('Lot 8 : filtres de paiement dans la feuille options', () {
    testWidgets('barre principale = statuts seuls, feuille fonctionnelle, '
        'bandeau non suivies', (tester) async {
      final now = DateTime.now();
      await _seed(tester, [
        _invoice(
          'inv-unpaid',
          client: 'Client Impayé',
          price: 5000,
          payments: const [],
          createdAt: now.subtract(const Duration(days: 2)),
        ),
        _invoice(
          'inv-partial',
          client: 'Client Acompte',
          price: 5000,
          payments: [
            Payment(
              amount: 2000,
              date: now,
              method: PaymentMethod.especes,
            ),
          ],
          createdAt: now.subtract(const Duration(days: 3)),
        ),
        _invoice(
          'inv-paid',
          client: 'Client Payé',
          price: 5000,
          payments: [
            Payment(
              amount: 5000,
              date: now,
              method: PaymentMethod.especes,
            ),
          ],
          createdAt: now.subtract(const Duration(days: 4)),
        ),
        _invoice(
          'inv-untracked',
          client: 'Client Non suivi',
          price: 5000,
          createdAt: now.subtract(const Duration(days: 40)),
        ),
        _invoice(
          'inv-provisional',
          client: 'Client Provisoire',
          price: 1,
          items: [
            InvoiceItem(name: 'Sans prix', quantity: 1, unitPrice: 1),
          ],
          payments: const [],
          createdAt: now.subtract(const Duration(days: 5)),
        ),
      ]);
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(HistoryScreen(onInvoiceUpdated: () {})));
      await _settle(tester);

      // La barre principale montre les 4 statuts, pas les puces paiement.
      for (final label in ['En cours', 'En livraison', 'Livrée', 'Archivée']) {
        expect(
          find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.text(label),
          ),
          findsWidgets,
        );
      }
      expect(find.text('Impayées'), findsNothing);
      expect(find.text('Non suivies'), findsNothing);

      Future<void> openFilter() async {
        await tester.tap(find.byTooltip('Options et tri'));
        await _settle(tester);
        expect(find.text('Filtrer par paiement'), findsOneWidget);
      }

      Future<void> choose(String label) async {
        await openFilter();
        await tester.ensureVisible(find.text(label));
        await tester.pump();
        await tester.tap(find.text(label));
        await _settle(tester);
      }

      await choose('Acompte');
      expect(find.text('Client Acompte'), findsOneWidget);
      expect(find.text('Client Impayé'), findsNothing);

      await choose('Payées');
      expect(find.text('Client Payé'), findsOneWidget);
      expect(find.text('Client Acompte'), findsNothing);

      await choose('Non suivies');
      expect(find.text('Client Non suivi'), findsOneWidget);
      expect(find.text('Client Payé'), findsNothing);

      // Retour à Tout, puis le bandeau des non suivies ouvre le filtre.
      await choose('Tout');
      expect(find.text('Client Impayé'), findsOneWidget);
      await tester.tap(
        find.textContaining('ancienne(s) facture(s) non suivie(s)'),
      );
      await _settle(tester);
      expect(find.text('Client Non suivi'), findsOneWidget);
      expect(find.text('Client Impayé'), findsNothing);

      await choose('Tout');
      await choose('Prix à confirmer');
      expect(find.text('Client Provisoire'), findsOneWidget);
      expect(find.text('Client Non suivi'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 dp / 1.3 : feuille options et barre sans débordement',
        (tester) async {
      for (final edition in [Edition.admin, Edition.client]) {
        Edition.debugOverride = edition;
        await _seed(tester, [
          _invoice('inv-1', price: 5000, payments: const []),
        ]);
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _app(HistoryScreen(onInvoiceUpdated: () {}), scaled: true),
        );
        await _settle(tester);
        await tester.tap(find.byTooltip('Options et tri'));
        await _settle(tester);
        expect(find.text('Filtrer par paiement'), findsOneWidget);
        await tester.ensureVisible(find.text('Impayées'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester);
      }
      Edition.resetOverride();
    });
  });
}
