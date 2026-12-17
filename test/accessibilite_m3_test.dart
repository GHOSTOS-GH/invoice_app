// test/accessibilite_m3_test.dart
// Recette finale — accessibilité : contrastes AA des accents sur les nouveaux
// composants, libellés vocaux des montants/statuts/badges, boutons-icônes.

import 'dart:math' as math;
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
import 'package:invoice_app/models/receipt_settings.dart';
import 'package:invoice_app/screens/client_detail_screen.dart';
import 'package:invoice_app/screens/clients_screen.dart';
import 'package:invoice_app/screens/debts_screen.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/screens/home_screen.dart';
import 'package:invoice_app/screens/invoice_detail_screen.dart';
import 'package:invoice_app/screens/new_invoice_screen.dart';
import 'package:invoice_app/screens/settings/appearance_page.dart';
import 'package:invoice_app/screens/settings/payments_page.dart';
import 'package:invoice_app/screens/settings_screen.dart';
import 'package:invoice_app/screens/share_invoice_screen.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_image_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/payment_settings_service.dart';
import 'package:invoice_app/services/receipt_settings_service.dart';
import 'package:invoice_app/theme/app_colors.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/utils/formatters.dart';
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

Color _blend(Color foreground, Color background, double alpha) =>
    Color.lerp(background, foreground, alpha)!;

Invoice _invoice({
  String id = 'inv-1',
  List<Payment>? payments,
  int price = 10000,
}) =>
    Invoice(
      id: id,
      clientName: 'Awa Ndiaye',
      createdAt: DateTime(2026, 12, 10),
      items: [InvoiceItem(name: 'Riz', quantity: 1, unitPrice: price)],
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

Widget _app(Widget home, {bool dark = false}) => MaterialApp(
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
      home: home,
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _seed(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  HistoryService.resetCacheForTests();
  ClientService.instance.resetForTests();
  PaymentSettingsService.instance.resetForTests();
  await tester.runAsync(() async {
    InvoiceRepository().resetForTests();
    await InvoiceRepository().load();
    await InvoiceRepository().replaceAll([
      _invoice(payments: [])
    ]);
    await ClientService.instance.load();
    await ClientService.instance.saveInfo(
      'Awa Ndiaye',
      phone: '77 123 45 67',
    );
    await PaymentSettingsService.instance.loadSettings();
  });
}

void _expectIconButtonsAccessible(WidgetTester tester, String screen) {
  final elements = find.byType(IconButton).evaluate().toList();
  for (final element in elements) {
    final button = element.widget as IconButton;
    var labelled = button.tooltip != null && button.tooltip!.trim().isNotEmpty;
    if (!labelled) {
      final icon = button.icon;
      if (icon is Icon &&
          icon.semanticLabel != null &&
          icon.semanticLabel!.trim().isNotEmpty) {
        labelled = true;
      }
    }
    if (!labelled) {
      element.visitAncestorElements((ancestor) {
        final widget = ancestor.widget;
        if (widget is Semantics &&
            widget.properties.label != null &&
            widget.properties.label!.trim().isNotEmpty) {
          labelled = true;
          return false;
        }
        return true;
      });
    }
    expect(
      labelled,
      isTrue,
      reason: '$screen : bouton-icône sans tooltip ni Semantics',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReceiptSettingsService.settingsNotifier.value = ReceiptSettings.defaults();
    DocumentSettingsService.settingsNotifier.value = DocumentSettings.defaults();
  });

  group('Contraste AA des nouveaux composants (6 accents × 3 thèmes)', () {
    test('jetons, badges doux, puces et statuts', () {
      for (final accent in Accent.values) {
        final palettes = <String, AppColors>{
          '$accent clair': AppColors.lightFor(accent),
          '$accent sombre': AppColors.darkFor(accent),
          '$accent profond': AppColors.darkFor(accent, variant: DarkVariant.deep),
        };
        for (final entry in palettes.entries) {
          final label = entry.key;
          final c = entry.value;
          // Textes sur toutes les surfaces.
          for (final surface in [
            ('surface', c.surface),
            ('canvas', c.canvas),
            ('surfaceRaised', c.surfaceRaised),
          ]) {
            _expectAa('$label textStrong / ${surface.$1}',
                c.textStrong, surface.$2);
            _expectAa('$label textBody / ${surface.$1}',
                c.textBody, surface.$2);
          }
          _expectAa('$label textStrong / surfaceAlt', c.textStrong, c.surfaceAlt);
          _expectAa('$label primary / surface', c.primary, c.surface);
          _expectAa('$label primary / canvas', c.primary, c.canvas);
          _expectAa('$label primary / surfaceRaised',
              c.primary, c.surfaceRaised);
          // Héros et boutons pleins.
          _expectAa('$label onPrimary / primary', c.onPrimary, c.primary);
          _expectAa('$label onPrimary / heroStart', c.onPrimary, c.heroStart);
          _expectAa('$label onPrimary / heroEnd', c.onPrimary, c.heroEnd);
          // Badges doux (paiements, prix à confirmer, dettes).
          _expectAa('$label success / successSoft', c.success, c.successSoft);
          _expectAa('$label warning / warningSoft', c.warning, c.warningSoft);
          _expectAa('$label danger / dangerSoft', c.danger, c.dangerSoft);
          // Puce sélectionnée (fond primary à 12 % sur surface) : texte primary
          // et compteur onPrimary sur primary.
          final chipSelectedBg = _blend(c.primary, c.surface, 0.12);
          final chipForeground = label.endsWith('clair')
              ? c.primaryStrong
              : c.primary;
          _expectAa('$label puce sélectionnée', chipForeground, chipSelectedBg);
          _expectAa('$label compteur de puce', c.onPrimary, c.primary);
          // Puce non sélectionnée et badge « Prix à confirmer ».
          _expectAa('$label puce non sélectionnée', c.textBody, c.surface);
          _expectAa(
            '$label prix à confirmer',
            c.warning,
            c.warningSoft,
          );
          // Statuts des factures.
          for (final status in InvoiceStatus.values) {
            final p = c.statusOf(status);
            _expectAa(
              '$label statut ${status.label}',
              p.foreground,
              p.background,
            );
          }
        }
      }
    });
  });

  group('Lecture vocale des montants, badges et statuts', () {
    testWidgets('montants en francs CFA, statuts et badges de paiement',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final unpaid = _invoice(payments: const []);
      final partial = _invoice(
        payments: [
          Payment(
            amount: 7700,
            date: DateTime(2026, 12, 10),
            method: PaymentMethod.especes,
          ),
        ],
      );
      final paid = _invoice(
        payments: [
          Payment(
            amount: 10000,
            date: DateTime(2026, 12, 10),
            method: PaymentMethod.especes,
          ),
        ],
      );
      await tester.pumpWidget(_app(Scaffold(
        body: Column(
          children: [
            const AmountText(7700),
            const AnimatedAmount(amount: 7700),
            const StatusBadge(status: InvoiceStatus.livree),
            PaymentStatusBadge(invoice: paid),
            PaymentStatusBadge(invoice: partial),
            PaymentStatusBadge(invoice: unpaid),
            const ProvisionalBadge(),
            const AppChip(label: 'Tous', count: 3),
          ],
        ),
      )));
      expect(
        find.bySemanticsLabel('7 700 francs CFA'),
        findsNWidgets(2),
      );
      expect(find.bySemanticsLabel('Facture livrée'), findsOneWidget);
      expect(find.bySemanticsLabel('Facture payée'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Facture avec acompte, reste 2 300 francs CFA'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Facture impayée'), findsOneWidget);
      expect(find.bySemanticsLabel('Prix à confirmer'), findsOneWidget);
      expect(find.bySemanticsLabel('Tous, 3'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('le badge de paiement est lu sur l’Historique',
        (tester) async {
      final semantics = tester.ensureSemantics();
      _tallView(tester);
      await tester.runAsync(() async {
        InvoiceRepository().resetForTests();
        await InvoiceRepository().load();
        await InvoiceRepository().replaceAll([
          _invoice(id: 'inv-paid', payments: [
            Payment(
              amount: 10000,
              date: DateTime(2026, 12, 10),
              method: PaymentMethod.especes,
            ),
          ]),
        ]);
      });
      await tester.pumpWidget(_app(HistoryScreen(onInvoiceUpdated: () {})));
      await _settle(tester);
      expect(find.bySemanticsLabel(RegExp('Facture payée')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Facture en cours')), findsWidgets);
      expect(
        find.bySemanticsLabel(RegExp('10 000 francs CFA')),
        findsWidgets,
      );
      semantics.dispose();
    });
  });

  group('Boutons-icônes et cibles tactiles', () {
    testWidgets('tous les boutons-icônes des écrans ont tooltip ou Semantics',
        (tester) async {
      _tallView(tester);
      await _seed(tester);
      final invoice = InvoiceRepository().invoices.single;
      final screens = <String, Widget Function()>{
        'Accueil': () => HomeScreen(
              onNewInvoice: () {},
              onOpenSettings: () {},
              onOpenHistory: (_) {},
            ),
        'Création': () => NewInvoiceScreen(onInvoiceCreated: () {}),
        'Historique': () => HistoryScreen(onInvoiceUpdated: () {}),
        'Détail': () =>
            InvoiceDetailScreen(invoice: invoice, onInvoiceUpdated: () {}),
        'Clients': () => const ClientsScreen(),
        'Fiche client': () =>
            const ClientDetailScreen(clientName: 'Awa Ndiaye'),
        'Dettes': () => const DebtsScreen(),
        'Paiements': () => const PaymentsSettingsPage(),
        'Paramètres admin': () =>
            const SettingsScreen(edition: Edition.admin),
        'Paramètres client': () =>
            const SettingsScreen(edition: Edition.client),
        'Apparence': () => const AppearancePage(),
        'Partage': () => ShareInvoiceScreen(
              invoice: invoice,
              imageService: _StubRenderer(),
              settingsLoader: () async => const DocumentSettings(),
            ),
      };
      for (final entry in screens.entries) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(_app(entry.value()));
        await _settle(tester);
        _expectIconButtonsAccessible(tester, entry.key);
      }
    });

    testWidgets('badges, pastilles et barre de navigation : 48 dp minimum',
        (tester) async {
      await tester.pumpWidget(_app(Scaffold(
        body: Column(
          children: [
            AppChip(label: 'Filtre', onSelected: (_) {}),
            ProvisionalBadge(onTap: () {}),
            const StatusBadge(status: InvoiceStatus.enCours),
            const AppChip(label: 'Accent Bleu', onSelected: null),
          ],
        ),
      )));
      final chip = tester.getSize(find.byType(AppChip).first);
      expect(chip.height, greaterThanOrEqualTo(48));
      final badge = tester.getSize(find.byType(ProvisionalBadge));
      expect(badge.height, greaterThanOrEqualTo(48));
      expect(badge.width, greaterThanOrEqualTo(48));
      final accent = tester.getSize(find.byType(AppChip).last);
      expect(accent.height, greaterThanOrEqualTo(48));
    });

    test('formatCurrencySpoken : singulier et pluriel', () {
      expect(formatCurrencySpoken(7700), '7 700 francs CFA');
      expect(formatCurrencySpoken(1), '1 franc CFA');
      expect(formatNumberSpoken(125000), '125 000');
    });
  });
}
