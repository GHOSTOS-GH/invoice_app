import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/main.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/models/receipt_settings.dart';
import 'package:invoice_app/screens/receipt_preview_screen.dart';
import 'package:invoice_app/services/auth_service.dart';
import 'package:invoice_app/services/demo_service.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/license_service.dart';
import 'package:invoice_app/services/pdf_service.dart';
import 'package:invoice_app/services/receipt_settings_service.dart';
import 'package:invoice_app/utils/formatters.dart';
import 'package:invoice_app/widgets/floating_pill_nav.dart';
import 'package:invoice_app/widgets/product_grid_sheet.dart';

const String _productsJson = '''
[
  {"id": "p1", "name": "Riz parfumé", "category": "Céréales"},
  {"id": "p2", "name": "Huile rouge", "category": "Épicerie"},
  {"id": "p3", "name": "Savon", "category": "Hygiène"}
]
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('fr_FR', null);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'products': _productsJson});
    InvoiceRepository().resetForTests();
    HistoryService.resetCacheForTests();
    ReceiptSettingsService.settingsNotifier.value = ReceiptSettings.defaults();
    DocumentSettingsService.settingsNotifier.value =
        DocumentSettings.defaultsFor(Edition.client);
    await InvoiceRepository().load();
  });

  testWidgets(
    'démo, filigrane, expiration, activation, parcours A et relance',
    (tester) async {
      final scenario = await _ClientScenario.create();
      addTearDown(scenario.demoService.dispose);

      await tester.pumpWidget(scenario.app());
      await tester.pumpAndSettle();
      expect(find.text('Démo : 15:00 restantes'), findsOneWidget);
      expect(find.text('Payer maintenant'), findsOneWidget);

      final invoice = _sampleInvoice('Facture de démonstration');
      final pdfService = PdfService(demoService: scenario.demoService);
      final demoPdf = await pdfService.generatePdf(
        invoice,
        settings: DocumentSettings.defaultsFor(Edition.client),
      );
      final regularPdf = await pdfService.generatePdf(
        invoice,
        settings: DocumentSettings.defaultsFor(Edition.client),
        isDemo: false,
      );
      expect(String.fromCharCodes(demoPdf.take(5)), '%PDF-');
      expect(demoPdf, isNot(equals(regularPdf)));

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ReceiptPreviewScreen(
            invoice: invoice,
            demoService: scenario.demoService,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Mode démo : l’impression des reçus est désactivée.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Imprimer Wi-Fi'),
            )
            .onPressed,
        isNull,
      );
      navigator.pop();
      await tester.pumpAndSettle();

      scenario.ticker.advance(const Duration(minutes: 15));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Activation requise'), findsOneWidget);

      await _activate(tester, scenario.activationKey.value);
      await _completeOnboarding(tester, passwordEnabled: true);
      expect(find.text('Connexion'), findsOneWidget);
      await _login(tester);
      expect(find.byType(FloatingPillNav), findsOneWidget);

      await _createThreeItemInvoice(tester);
      expect(find.text('Client Recette A'), findsOneWidget);
      expect(find.text(formatCurrency(7500)), findsWidgets);
      expect(InvoiceRepository().invoices.single.payableTotal, 7500);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      final restartedScenario = await _ClientScenario.create();
      addTearDown(restartedScenario.demoService.dispose);
      await tester.pumpWidget(restartedScenario.app());
      await tester.pumpAndSettle();
      expect(find.byType(FloatingPillNav), findsOneWidget);
      expect(find.text('Activation requise'), findsNothing);
      expect(find.text('Votre entreprise'), findsNothing);
      expect(find.text('Guide d’utilisation'), findsNothing);
      expect(
          (await restartedScenario.licenseService.load()).isLicensed, isTrue);
      expect(InvoiceRepository().invoices.single.payableTotal, 7500);
    },
  );

  testWidgets(
    'démo, expiration, activation, parcours B sans mot de passe et relance',
    (tester) async {
      final scenario = await _ClientScenario.create();
      addTearDown(scenario.demoService.dispose);

      await tester.pumpWidget(scenario.app());
      await tester.pumpAndSettle();
      expect(find.text('Démo : 15:00 restantes'), findsOneWidget);

      scenario.ticker.advance(const Duration(minutes: 15));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Activation requise'), findsOneWidget);

      await _activate(tester, scenario.activationKey.value);
      await _completeOnboarding(tester, passwordEnabled: false);
      await tester.pumpAndSettle();
      expect(find.byType(FloatingPillNav), findsOneWidget);
      expect(find.text('Connexion'), findsNothing);

      await _createThreeItemInvoice(tester, clientName: 'Client Recette B');
      expect(find.text('Client Recette B'), findsOneWidget);
      expect(InvoiceRepository().invoices.single.payableTotal, 7500);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      final restartedScenario = await _ClientScenario.create();
      addTearDown(restartedScenario.demoService.dispose);
      await tester.pumpWidget(restartedScenario.app());
      await tester.pumpAndSettle();
      expect(find.byType(FloatingPillNav), findsOneWidget);
      expect(find.text('Activation requise'), findsNothing);
      expect(find.text('Votre entreprise'), findsNothing);
      expect(find.text('Guide d’utilisation'), findsNothing);
      expect(find.text('Connexion'), findsNothing);
      expect(
          (await restartedScenario.licenseService.load()).isLicensed, isTrue);
      expect(InvoiceRepository().invoices.single.payableTotal, 7500);
    },
  );

  test(
      'refuse un autre appareil et conserve code/clé après effacement des prefs',
      () async {
    final seed = _testSeed();
    final signer = LicenseSigner(seed);
    final publicKey = await signer.extractPublicKey();
    const deviceId = 'client-test-device';
    final requestCode = await RequestCode.fromDeviceId(deviceId);
    final activationKey = await signer.sign(requestCode);
    final otherRequestCode = await RequestCode.fromDeviceId('autre-appareil');
    final otherKey = await signer.sign(otherRequestCode);
    final service = LicenseService(
      deviceIdentifierProvider: () async => deviceId,
      publicKey: CrockfordBase32.encode(publicKey.bytes),
    );

    expect(
      await service.activate(otherKey.value),
      LicenseActivationResult.invalidSignature,
    );

    final firstSnapshot = await service.load();
    final preferences = await SharedPreferences.getInstance();
    await preferences.clear();
    final reinstalledService = LicenseService(
      deviceIdentifierProvider: () async => deviceId,
      publicKey: CrockfordBase32.encode(publicKey.bytes),
    );
    final reinstalledSnapshot = await reinstalledService.load();

    expect(reinstalledSnapshot.requestCode, firstSnapshot.requestCode);
    expect(await signer.sign(reinstalledSnapshot.requestCode), activationKey);
    expect(
      await reinstalledService.activate(activationKey.value),
      LicenseActivationResult.activated,
    );
    expect((await reinstalledService.load()).isLicensed, isTrue);
  });
}

class _ClientScenario {
  _ClientScenario({
    required this.demoService,
    required this.ticker,
    required this.licenseService,
    required this.activationKey,
    required this.authService,
    required this.documentSettingsService,
  });

  final DemoService demoService;
  final _FakeDemoTicker ticker;
  final LicenseService licenseService;
  final ActivationKey activationKey;
  final AuthService authService;
  final DocumentSettingsService documentSettingsService;

  static Future<_ClientScenario> create() async {
    const deviceId = 'client-e2e-device';
    final signer = LicenseSigner(_testSeed());
    final publicKey = await signer.extractPublicKey();
    final requestCode = await RequestCode.fromDeviceId(deviceId);
    final activationKey = await signer.sign(requestCode);
    final ticker = _FakeDemoTicker();
    final fixedClock = DateTime(2026, 11, 15, 12);
    final demoService = DemoService(
      ticker: ticker,
      clock: () => fixedClock,
    );

    return _ClientScenario(
      demoService: demoService,
      ticker: ticker,
      licenseService: LicenseService(
        deviceIdentifierProvider: () async => deviceId,
        publicKey: CrockfordBase32.encode(publicKey.bytes),
        clock: () => fixedClock,
      ),
      activationKey: activationKey,
      authService: AuthService(edition: Edition.client),
      documentSettingsService: DocumentSettingsService(
        edition: Edition.client,
      ),
    );
  }

  Widget app() => InvoiceApp(
        edition: Edition.client,
        authService: authService,
        licenseService: licenseService,
        demoService: demoService,
        documentSettingsService: documentSettingsService,
      );
}

class _FakeDemoTicker implements DemoTicker {
  Duration _elapsed = Duration.zero;
  bool _isRunning = false;

  @override
  Duration get elapsed => _elapsed;

  @override
  bool get isRunning => _isRunning;

  void advance(Duration duration) {
    if (_isRunning) _elapsed += duration;
  }

  @override
  void reset() => _elapsed = Duration.zero;

  @override
  void start() => _isRunning = true;

  @override
  void stop() => _isRunning = false;
}

Uint8List _testSeed() =>
    Uint8List.fromList(List<int>.generate(32, (index) => index + 1));

Invoice _sampleInvoice(String clientName) => Invoice(
      id: '20261115120000',
      clientName: clientName,
      createdAt: DateTime(2026, 11, 15, 12),
      items: [
        InvoiceItem(name: 'Article test', quantity: 1, unitPrice: 1000),
      ],
    );

Future<void> _activate(WidgetTester tester, String activationKey) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Clé d’activation'),
    activationKey,
  );
  await tester.scrollUntilVisible(
    find.text('Activer'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.text('Activer'));
  await tester.pumpAndSettle();
  expect(find.text('Bienvenue dans Facturier'), findsOneWidget);
}

Future<void> _completeOnboarding(
  WidgetTester tester, {
  required bool passwordEnabled,
}) async {
  await _tap(tester, 'Suivant');
  await tester.enterText(find.byType(TextField).first, 'Boutique Recette');
  await _tap(tester, 'Suivant');
  await _tap(tester, 'Passer');
  await _tap(tester, 'Suivant');

  if (passwordEnabled) {
    await _tap(tester, 'Oui, protéger l’application');
    await tester.enterText(find.byType(TextField).at(0), 'Boutique');
    await tester.enterText(find.byType(TextField).at(1), '2468');
    await tester.enterText(find.byType(TextField).at(2), '2468');
  }
  await _tap(tester, 'Suivant');
  await _tap(tester, 'Suivant');
  await _tap(tester, 'Passer');
  await _tap(tester, 'Terminer');
  expect(find.text('Guide d’utilisation'), findsOneWidget);
  await _tap(tester, 'Passer');
}

Future<void> _login(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'Boutique');
  await tester.enterText(find.byType(TextFormField).at(1), '2468');
  await _tap(tester, 'Se connecter');
}

Future<void> _createThreeItemInvoice(
  WidgetTester tester, {
  String clientName = 'Client Recette A',
}) async {
  if (find.text('Nouvelle Facture').evaluate().isEmpty) {
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.byTooltip('Nouvelle facture'),
      ),
    );
    await tester.pumpAndSettle();
  }
  await tester.enterText(
    find.widgetWithText(TextField, 'Nom du client (optionnel)'),
    clientName,
  );
  await tester.pumpAndSettle();
  await _addItem(tester, product: 'Riz parfumé', quantity: '2', price: '1500');
  await _addItem(tester, product: 'Huile rouge', quantity: '1', price: '2500');
  await _addItem(tester, product: 'Savon', quantity: '4', price: '500');
  expect(find.text(formatCurrency(7500)), findsWidgets);
  await tester.tap(find.text('Finaliser'));
  await tester.pump();
  expect(InvoiceRepository().invoices.single.payableTotal, 7500);
  // Laisse l'écriture du repository (asynchrone réelle) se terminer, puis
  // déroule la coche de succès et la fermeture de l'écran plein écran.
  await tester.runAsync(() => Future<void>.delayed(
        const Duration(milliseconds: 20),
      ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1000));
  await tester.runAsync(() => Future<void>.delayed(
        const Duration(milliseconds: 20),
      ));
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

Future<void> _addItem(
  WidgetTester tester, {
  required String product,
  required String quantity,
  required String price,
}) async {
  await tester.tap(find.byTooltip('Ajouter un article').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Appuyez pour choisir un produit'));
  await tester.pumpAndSettle();
  // Cible la tuile de la grille produits (et non un article déjà ajouté).
  await tester.tap(
    find.descendant(
      of: find.byType(ProductGridSheet),
      matching: find.text(product),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(
      find.widgetWithText(TextField, 'Quantité *'), quantity);
  await tester.enterText(
    find.widgetWithText(TextField, 'Prix unitaire (FCFA)'),
    price,
  );
  await tester.tap(find.text('Ajouter l\'article'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final finder = find.text(label).first;
  tester.testTextInput.hide();
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}
