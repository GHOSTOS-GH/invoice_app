// test/design_m2_test.dart
// Prompt 2 — design : jetons, accents, mouvement, navigation, Accueil,
// Historique, création, Stats et Réglages.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/main.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/models/receipt_settings.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/screens/home_screen.dart';
import 'package:invoice_app/screens/new_invoice_screen.dart';
import 'package:invoice_app/screens/settings/appearance_page.dart';
import 'package:invoice_app/screens/settings_screen.dart';
import 'package:invoice_app/screens/stats_screen.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/receipt_settings_service.dart';
import 'package:invoice_app/services/storage_service.dart';
import 'package:invoice_app/state/history_filter_request.dart';
import 'package:invoice_app/theme/app_colors.dart';
import 'package:invoice_app/theme/app_elevation.dart';
import 'package:invoice_app/theme/app_radius.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/theme/app_typography.dart';
import 'package:invoice_app/theme/theme_controller.dart';
import 'package:invoice_app/utils/formatters.dart';
import 'package:invoice_app/widgets/floating_pill_nav.dart';
import 'package:invoice_app/widgets/motion/motion.dart';
import 'package:invoice_app/widgets/payment_status_badge.dart';
import 'package:invoice_app/widgets/ui/ui.dart';

double _luminance(Color color) {
  double linear(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linear(color.r) +
      0.7152 * linear(color.g) +
      0.0722 * linear(color.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void _expectAa(String label, Color a, Color b, {double min = 4.5}) {
  expect(
    _contrast(a, b),
    greaterThanOrEqualTo(min),
    reason: '$label : ${_contrast(a, b).toStringAsFixed(2)} < $min',
  );
}

Future<void> _pumpFrames(WidgetTester tester,
    {int count = 30, int ms = 50}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

void _setSurface(WidgetTester tester, {Size size = const Size(420, 900)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Invoice _invoice({
  required String id,
  required String client,
  required DateTime createdAt,
  int unitPrice = 3000,
  InvoiceStatus status = InvoiceStatus.enCours,
  List<Payment>? payments,
}) =>
    Invoice(
      id: id,
      clientName: client,
      createdAt: createdAt,
      status: status,
      payments: payments,
      items: [
        InvoiceItem(
          id: 'item-$id',
          name: 'Article $id',
          quantity: 1,
          unitPrice: unitPrice,
        ),
      ],
    );

Widget _app(Widget home, {ThemeData? theme}) =>
    MaterialApp(theme: theme ?? AppTheme.light, home: home);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReceiptSettingsService.settingsNotifier.value = ReceiptSettings.defaults();
    DocumentSettingsService.settingsNotifier.value = DocumentSettings.defaults();
  });

  tearDown(() async {
    final controller = ThemeController.instance;
    await controller.setAccent(Accent.blue);
    await controller.setDarkVariant(DarkVariant.normal);
    await controller.setMode(ThemeMode.system);
  });

  group('Fondations visuelles', () {
    test('contraste AA des 6 accents × clair / sombre / profond', () {
      for (final accent in Accent.values) {
        final light = AppColors.lightFor(accent);
        final dark = AppColors.darkFor(accent);
        final deep = AppColors.darkFor(accent, variant: DarkVariant.deep);
        for (final entry in [
          ('$accent clair', light, light.canvas),
          ('$accent sombre', dark, dark.canvas),
          ('$accent profond', deep, deep.canvas),
        ]) {
          final label = entry.$1;
          final c = entry.$2;
          _expectAa('$label textStrong / surface', c.textStrong, c.surface);
          _expectAa('$label textBody / surface', c.textBody, c.surface);
          _expectAa('$label onPrimary / primary', c.onPrimary, c.primary);
          _expectAa('$label onPrimary / heroStart', c.onPrimary, c.heroStart);
          _expectAa('$label onPrimary / heroEnd', c.onPrimary, c.heroEnd);
          _expectAa('$label primary / surface', c.primary, c.surface);
          _expectAa('$label textStrong / canvas', c.textStrong, c.canvas);
          expect(c.surfaceRaised, isNot(equals(c.surfaceAlt)));
        }
      }
    });

    test('jetons, rayons et élévations', () {
      expect(AppRadius.lg, 24);
      expect(AppRadius.xl, 28);
      expect(AppRadius.pill, 999);
      final shadow = AppColors.light.shadow;
      expect(AppElevation.level0, isEmpty);
      expect(AppElevation.level1(shadow), hasLength(1));
      expect(AppElevation.level2(shadow), hasLength(1));
      expect(AppElevation.level3(shadow), hasLength(1));
      expect(AppElevation.level1(shadow).single.blurRadius, lessThan(16));
    });

    testWidgets('montants en chiffres tabulaires', (tester) async {
      await tester.pumpWidget(_app(Scaffold(
        body: Column(
          children: [
            const AmountText(7500),
            const AnimatedAmount(amount: 7500),
            PaymentBadge(invoice: _PaymentFixture.invoice),
          ],
        ),
      )));
      final amount = tester.widget<Text>(
        find.text(formatCurrency(7500)).first,
      );
      expect(amount.style?.fontFeatures, isNotNull);
      expect(amount.style!.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(
        AppTypography.heroAmount.fontSize,
        34,
      );
      expect(AppTypography.heroAmount.fontWeight, FontWeight.w700);
      expect(AppTypography.heroAmount.fontFeatures,
          contains(const FontFeature.tabularFigures()));
    });

    testWidgets('mouvement instantané si animations désactivées',
        (tester) async {
      await tester.pumpWidget(_app(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Column(
              children: [
                AnimatedAmount(amount: 7500),
                FadeSlideIn(index: 4, child: Text('Cascade')),
                SuccessCheck(),
                ShimmerBox(height: 20),
              ],
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(find.text(formatCurrency(7500)), findsOneWidget);
      expect(find.text('Cascade'), findsOneWidget);
      expect(find.byType(FadeSlideIn), findsOneWidget);
    });

    testWidgets('persistance accent et variante sombre', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = ThemeController.instance;
      await controller.load();
      expect(controller.accent, Accent.blue);
      expect(controller.darkVariant, DarkVariant.normal);

      await controller.setAccent(Accent.violet);
      await controller.setDarkVariant(DarkVariant.deep);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ThemeController.accentKey), 'violet');
      expect(prefs.getString(ThemeController.darkVariantKey), 'profond');

      await controller.load();
      expect(controller.accent, Accent.violet);
      expect(controller.darkVariant, DarkVariant.deep);
    });

    testWidgets('page Apparence : 6 pastilles, coche et sombre profond',
        (tester) async {
      _setSurface(tester, size: const Size(360, 1200));
      await tester.pumpWidget(_app(const AppearancePage()));
      await tester.pumpAndSettle();
      for (final accent in Accent.values) {
        expect(find.bySemanticsLabel('Accent ${accent.label}'), findsOneWidget);
      }
      await tester.tap(find.bySemanticsLabel('Accent Vert').first);
      await tester.pumpAndSettle();
      expect(ThemeController.instance.accent, Accent.green);
      await tester.scrollUntilVisible(
        find.text('Sombre profond'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(ThemeController.instance.darkVariant, DarkVariant.deep);
    });

    testWidgets('320 dp / textScaler 1.3 : Accueil et Apparence clair/sombre',
        (tester) async {
      InvoiceRepository().resetForTests();
      for (final dark in [false, true]) {
        _setSurface(tester, size: const Size(320, 760));
        await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: _app(
            HomeScreen(
              onNewInvoice: () {},
              onOpenSettings: () {},
              onOpenHistory: (_) {},
            ),
            theme: dark
                ? AppTheme.darkFor(Accent.violet, variant: DarkVariant.deep)
                : AppTheme.lightFor(Accent.green),
          ),
        ));
        await _pumpFrames(tester, count: 20);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: _app(
            const AppearancePage(),
            theme: dark ? AppTheme.dark : AppTheme.light,
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('Navigation et Accueil', () {
    testWidgets('Accueil : calculs du jour, variation, dettes et brouillon',
        (tester) async {
      _setSurface(tester);
      final now = DateTime.now();
      final monday = mondayOfWeek(now);
      final previousMonday = monday.subtract(const Duration(days: 7));
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().replaceAll([
          _invoice(
            id: '20261216000001',
            client: 'Client Aujourd\'hui',
            createdAt: monday.add(const Duration(hours: 9)),
          ),
          _invoice(
            id: '20261215000002',
            client: 'Client Hier',
            createdAt: previousMonday.add(const Duration(hours: 9)),
            unitPrice: 1500,
          ),
          _invoice(
            id: '20261214000003',
            client: 'Client Dette',
            createdAt: monday.add(const Duration(hours: 10)),
            unitPrice: 2000,
            payments: const [],
          ),
        ]);
        await StorageService().saveDraft(Invoice(
          id: 'draft',
          clientName: 'Awa Brouillon',
          createdAt: now,
          items: [
            InvoiceItem(id: 'd1', name: 'Riz', quantity: 2, unitPrice: 500),
          ],
        ));
      });

      final hourly = DateTime.now().hour;
      final greeting = hourly < 12
          ? 'Bonjour'
          : (hourly < 18 ? 'Bon après-midi' : 'Bonsoir');
      var openedNew = 0;
      HistoryFilterRequest? captured;
      await tester.pumpWidget(_app(HomeScreen(
        onNewInvoice: () => openedNew++,
        onOpenSettings: () {},
        onOpenHistory: (r) => captured = r,
      )));
      await _pumpFrames(tester, count: 30);

      expect(find.textContaining(greeting), findsOneWidget);
      expect(find.text(DocumentSettings.defaults().businessName), findsOneWidget);
      expect(find.text('Cette semaine'), findsOneWidget);
      expect(find.text(formatWeekRange(monday)), findsOneWidget);
      expect(find.text(formatCurrency(5000)), findsWidgets);
      expect(find.textContaining('+233 % vs semaine précédente'), findsOneWidget);
      expect(find.text('2 factures'), findsWidgets);
      expect(find.text('1 facture'), findsWidgets);
      expect(find.text(formatCurrency(2000)), findsWidgets);
      expect(find.text('Brouillon en cours'), findsOneWidget);
      expect(find.textContaining('Awa Brouillon'), findsOneWidget);
      expect(find.text('Dernières factures'), findsOneWidget);

      await tester.tap(find.text('En cours / En livraison'));
      await tester.pump();
      expect(captured, isNotNull);
      expect(captured!.statuses, contains(InvoiceStatus.enCours));
      expect(captured!.statuses, contains(InvoiceStatus.enLivraison));

      await tester.tap(find.text('Tout voir'));
      await tester.pump();
      expect(captured!.statuses, isEmpty);

      await tester.tap(find.text('Reprendre'));
      await _pumpFrames(tester);
      expect(openedNew, 1);
    });

    testWidgets('Accueil vide : illustration et première facture',
        (tester) async {
      _setSurface(tester);
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await StorageService().clearDraft();
      });
      var opened = 0;
      await tester.pumpWidget(_app(HomeScreen(
        onNewInvoice: () => opened++,
        onOpenSettings: () {},
        onOpenHistory: (_) {},
      )));
      await _pumpFrames(tester, count: 15);
      expect(find.text('Créer ma première facture'), findsOneWidget);
      await tester.tap(find.text('Créer ma première facture'));
      await _pumpFrames(tester, count: 5);
      expect(opened, 1);
    });

    testWidgets('MainScreen : barre pilule, + plein écran, clavier masqué',
        (tester) async {
      _setSurface(tester, size: const Size(420, 900));
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().replaceAll([]);
      });
      await tester.pumpWidget(_app(const MainScreen(edition: Edition.admin)));
      await _pumpFrames(tester, count: 20);
      expect(find.byType(FloatingPillNav), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      for (final label in ['Accueil', 'Historique', 'Stats', 'Réglages']) {
        expect(
          find.descendant(
            of: find.byType(FloatingPillNav),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
      expect(find.bySemanticsLabel('Nouvelle facture'), findsWidgets);

      // Bouton central : pousse la création en plein écran avec Fermer.
      await tester.tap(find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.byTooltip('Nouvelle facture'),
      ));
      await _pumpFrames(tester, count: 12);
      expect(find.text('Nouvelle Facture'), findsOneWidget);
      expect(find.byTooltip('Fermer'), findsOneWidget);
      // Fermer sauvegarde le brouillon et revient à l'Accueil.
      await tester.tap(find.byTooltip('Fermer'));
      await _pumpFrames(tester, count: 12);
      expect(find.text('Nouvelle Facture'), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);

      // Clavier ouvert : la barre disparaît.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      expect(find.byType(FloatingPillNav), findsNothing);
      tester.view.resetViewInsets();
      await tester.pump();
      expect(find.byType(FloatingPillNav), findsOneWidget);

      await tester.tap(find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.text('Historique'),
      ));
      await _pumpFrames(tester, count: 15);
      expect(find.byType(HistoryScreen), findsOneWidget);
    });

    testWidgets('lien profond Accueil → Historique filtré', (tester) async {
      _setSurface(tester);
      final now = DateTime.now();
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().replaceAll([
          _invoice(
            id: '20261216000011',
            client: 'Client EnCours',
            createdAt: now,
            status: InvoiceStatus.enCours,
          ),
          _invoice(
            id: '20261216000012',
            client: 'Client Livree',
            createdAt: now,
            status: InvoiceStatus.livree,
          ),
        ]);
      });
      historyFilterRequest.value = null;
      await tester.pumpWidget(_app(const MainScreen(edition: Edition.admin)));
      await _pumpFrames(tester, count: 25);
      expect(find.text('Client EnCours'), findsOneWidget);
      await tester.tap(find.text('En cours / En livraison'));
      await _pumpFrames(tester, count: 25);
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(find.text('Client EnCours'), findsOneWidget);
      expect(find.text('Client Livree'), findsNothing);
    });
  });

  group('Création, Historique, Détail', () {
    testWidgets('création : produits fréquents et prix suggéré',
        (tester) async {
      _setSurface(tester);
      SharedPreferences.setMockInitialValues({
        'products':
            '[{"id":"p1","name":"Riz parfumé","defaultPrice":1500},{"id":"p2","name":"Huile rouge","defaultPrice":2500}]',
      });
      final now = DateTime.now();
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().replaceAll([
          Invoice(
            id: 'past',
            clientName: 'Client',
            createdAt: now.subtract(const Duration(days: 1)),
            items: [
              InvoiceItem(id: 'i1', name: 'Riz parfumé', quantity: 5, unitPrice: 1500),
            ],
          ),
        ]);
      });
      await tester.pumpWidget(_app(NewInvoiceScreen(onInvoiceCreated: () {})));
      await _pumpFrames(tester, count: 20);
      expect(find.text('Produits fréquents'), findsOneWidget);
      expect(find.text('Riz parfumé'), findsOneWidget);

      await tester.tap(find.text('Riz parfumé'));
      await _pumpFrames(tester, count: 10);
      expect(find.text('Nouvel article'), findsOneWidget);
      final priceField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Prix unitaire (FCFA)'),
      );
      expect(priceField.controller?.text, '1500');
    });

    testWidgets('historique : en-têtes de jours, carte et annulation',
        (tester) async {
      _setSurface(tester);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().replaceAll([
          _invoice(
            id: '20261216000021',
            client: 'Awa Aujourd\'hui',
            createdAt: today.add(const Duration(hours: 8)),
          ),
          _invoice(
            id: '20261215000022',
            client: 'Moussa Hier',
            createdAt: yesterday.add(const Duration(hours: 8)),
          ),
        ]);
      });
      await tester.pumpWidget(_app(HistoryScreen(onInvoiceUpdated: () {})));
      await _pumpFrames(tester, count: 25);
      expect(find.text('Aujourd\'hui'), findsWidgets);
      expect(find.text('Hier'), findsWidgets);
      expect(find.textContaining('Réf. '), findsWidgets);
      expect(find.text('1 unité'), findsNWidgets(2));

      // Glissement : confirmation AVANT application du nouveau statut.
      await tester.drag(
        find.byKey(const Key('swipe_20261216000021')),
        const Offset(500, 0),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await _pumpFrames(tester, count: 8);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        InvoiceRepository().invoices.firstWhere((i) => i.id == '20261216000021').status,
        InvoiceStatus.enCours,
      );
      await tester.tap(find.text('Confirmer'));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await _pumpFrames(tester, count: 8);
      expect(
        InvoiceRepository().invoices.firstWhere((i) => i.id == '20261216000021').status,
        InvoiceStatus.enLivraison,
      );
      expect(find.text('ANNULER'), findsNothing);
    });
  });

  group('Stats et Réglages', () {
    testWidgets('Stats : KPI avec paiements connus, dettes et période',
        (tester) async {
      _setSurface(tester, size: const Size(480, 2200));
      final now = DateTime.now();
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().replaceAll([
          _invoice(
            id: 's1',
            client: 'Client Payé',
            createdAt: now,
            unitPrice: 3000,
            payments: [
              Payment(amount: 1000, date: now, method: PaymentMethod.especes),
            ],
          ),
          _invoice(
            id: 's2',
            client: 'Client Dette',
            createdAt: now,
            unitPrice: 2000,
            payments: const [],
          ),
        ]);
      });
      await tester.pumpWidget(_app(const StatsScreen()));
      await _pumpFrames(tester, count: 40);
      expect(find.text('Chiffre d\'affaires'), findsOneWidget);
      expect(find.text('Encaissé'), findsOneWidget);
      expect(find.text('À encaisser'), findsOneWidget);
      expect(find.text('Panier moyen'), findsOneWidget);
      expect(find.text('Dettes'), findsOneWidget);
      expect(find.text('Voir les dettes'), findsOneWidget);
      expect(find.text('7 jours'), findsOneWidget);
      expect(find.text('30 jours'), findsOneWidget);
      expect(find.text('Tout'), findsOneWidget);
      // CA = 5000, encaissé = 1000, à encaisser = 4000, panier = 2500.
      await _pumpFrames(tester, count: 15);
      expect(find.text(formatCurrency(5000)), findsWidgets);
      expect(find.text(formatCurrency(1000)), findsWidgets);
      expect(find.text(formatCurrency(4000)), findsWidgets);
      expect(find.text(formatCurrency(2500)), findsWidgets);
      await tester.tap(find.text('30 jours'));
      await _pumpFrames(tester, count: 15);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Réglages : profil, recherche et entrées par édition',
        (tester) async {
      _setSurface(tester, size: const Size(480, 2400));
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().replaceAll([]);
      });
      await tester.pumpWidget(_app(const SettingsScreen(edition: Edition.admin)));
      await _pumpFrames(tester, count: 15);
      expect(find.text(DocumentSettings.defaults().businessName), findsOneWidget);
      expect(find.text('Rechercher dans les réglages'), findsOneWidget);
      expect(find.text('Licence'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextField, 'Rechercher dans les réglages'),
        'Paiements',
      );
      await tester.pump();
      expect(find.text('Paiements'), findsWidgets);
      expect(find.text('Clients'), findsNothing);

      await tester.pumpWidget(_app(
        const KeyedSubtree(
          key: ValueKey('client-settings'),
          child: SettingsScreen(edition: Edition.client),
        ),
      ));
      await _pumpFrames(tester, count: 15);
      expect(find.text('Licence'), findsOneWidget);
      expect(find.text('Aide et contact'), findsOneWidget);
    });
  });
}

/// Valid fixture for static widget const usage.
abstract final class _PaymentFixture {
  static final Invoice invoice = Invoice(
    id: 'fixture',
    clientName: 'Client',
    createdAt: DateTime(2026, 1, 1),
    payments: const [],
    items: [
      InvoiceItem(id: 'i', name: 'Article', quantity: 1, unitPrice: 1000),
    ],
  );
}
