import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/app_gate.dart';
import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/receipt_settings.dart';
import 'package:invoice_app/screens/onboarding_screen.dart';
import 'package:invoice_app/screens/settings/security_page.dart';
import 'package:invoice_app/screens/tutorial_screen.dart';
import 'package:invoice_app/services/auth_service.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/product_image_store.dart';
import 'package:invoice_app/services/product_service.dart';
import 'package:invoice_app/services/receipt_settings_service.dart';
import 'package:invoice_app/theme/theme_controller.dart';

class _RecordingProductImageStore extends ProductImageStore {
  final Map<String, Uint8List> images = {};

  @override
  Future<File> writeBytes(String name, Uint8List bytes) async {
    images[name] = bytes;
    return File(name);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ThemeController.instance.value = ThemeMode.system;
    ReceiptSettingsService.settingsNotifier.value = ReceiptSettings.defaults();
    DocumentSettingsService.settingsNotifier.value =
        DocumentSettings.defaultsFor(Edition.client);
  });

  Future<void> tapLabel(WidgetTester tester, String label) async {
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

  Future<void> tapNext(WidgetTester tester) async {
    await tapLabel(tester, 'Suivant');
  }

  Future<void> goToSecurity(WidgetTester tester) async {
    await tapNext(tester);
    await tester.enterText(find.byType(TextField).first, 'Boutique Test');
    await tapNext(tester);
    await tapLabel(tester, 'Passer');
    await tapNext(tester);
  }

  testWidgets('le nom de l’entreprise obligatoire bloque le passage',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(onCompleted: () async {}),
      ),
    );
    await tapNext(tester);
    await tapNext(tester);

    expect(
      find.text('Le nom de l’entreprise est obligatoire.'),
      findsOneWidget,
    );
    expect(find.text('Votre entreprise'), findsOneWidget);
  });

  testWidgets(
      'termine sans mot de passe et synchronise facture, reçu et produit',
      (tester) async {
    var completed = false;
    final documentService = DocumentSettingsService(edition: Edition.client);
    final receiptService = ReceiptSettingsService();
    final productService = ProductService();
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          onCompleted: () async => completed = true,
          authService: AuthService(edition: Edition.client),
          documentSettingsService: documentService,
          receiptSettingsService: receiptService,
          productService: productService,
        ),
      ),
    );

    await tapNext(tester);
    await tester.enterText(find.byType(TextField).first, 'Boutique Test');
    await tester.enterText(find.byType(TextField).at(1), 'Dakar');
    await tester.enterText(find.byType(TextField).at(2), '77 123 45 67');
    await tester.enterText(find.byType(TextField).at(3), 'test@boutique.sn');
    await tester.enterText(find.byType(TextField).at(4), 'NINEA-123');
    await tapNext(tester);
    await tapLabel(tester, 'Passer');

    await tester.enterText(
        find.byType(TextField).at(0), 'Merci de votre visite');
    await tester.enterText(find.byType(TextField).at(1), 'À bientôt');
    await tapLabel(tester, 'Afficher le pied de page');
    await tapNext(tester);
    await tapNext(tester);
    await tapNext(tester);

    await tester.enterText(find.byType(TextField).at(0), 'Riz parfumé');
    await tapNext(tester);
    await tapLabel(tester, 'Terminer');

    expect(completed, isTrue);
    final document = await documentService.loadSettings();
    expect(document.businessName, 'Boutique Test');
    expect(document.businessAddress, 'Dakar');
    expect(document.businessPhone, '77 123 45 67');
    expect(document.businessEmail, 'test@boutique.sn');
    expect(document.businessRegistration, 'NINEA-123');
    expect(document.showFooter, isTrue);
    expect(document.footerLine1, 'Merci de votre visite');
    expect(document.footerLine2, 'À bientôt');

    final receipt = await receiptService.loadSettings();
    expect(receipt.shopName, document.businessName);
    expect(receipt.shopAddress, document.businessAddress);
    expect(receipt.shopPhone, document.businessPhone);
    expect(receipt.shopNinea, document.businessRegistration);
    expect(receipt.footerMessage, 'Merci de votre visite\nÀ bientôt');
    expect(receipt.showFooter, isTrue);

    final products = await productService.loadProducts();
    expect(products, hasLength(1));
    expect(products.single.name, 'Riz parfumé');
    expect(products.single.category, isEmpty);
    expect(
      (await SharedPreferences.getInstance())
          .getString(ThemeController.storageKey),
      'system',
    );

    final auth = AuthService(edition: Edition.client);
    expect(await auth.isPasswordEnabled, isFalse);
    expect(await auth.isAuthenticatedToday(), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_done'), isTrue);
  });

  testWidgets('active le mot de passe choisi pendant l’assistant',
      (tester) async {
    final auth = AuthService(edition: Edition.client);
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          onCompleted: () async {},
          authService: auth,
          documentSettingsService:
              DocumentSettingsService(edition: Edition.client),
        ),
      ),
    );

    await goToSecurity(tester);
    await tapLabel(tester, 'Oui, protéger l’application');
    await tester.enterText(find.byType(TextField).at(0), 'Boutique');
    await tester.enterText(find.byType(TextField).at(1), '2468');
    await tester.enterText(find.byType(TextField).at(2), '2468');
    await tapNext(tester);
    await tapNext(tester);
    await tapLabel(tester, 'Passer');
    await tapLabel(tester, 'Terminer');

    expect(await auth.isPasswordEnabled, isTrue);
    expect(await auth.isAuthenticatedToday(), isFalse);
    expect(await auth.login('Boutique', '2468'), isTrue);
  });

  testWidgets('ajoute seulement les aliments cochés avec leurs photos',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final productService = ProductService();
    final imageStore = _RecordingProductImageStore();

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: OnboardingScreen(
          onCompleted: () async {},
          authService: AuthService(edition: Edition.client),
          documentSettingsService:
              DocumentSettingsService(edition: Edition.client),
          productService: productService,
          productImageStore: imageStore,
        ),
      ),
    );

    await tapNext(tester);
    await tester.enterText(find.byType(TextField).first, 'Boutique Test');
    await tapNext(tester);
    await tapLabel(tester, 'Passer');
    await tapNext(tester);
    await tapNext(tester);
    await tapNext(tester);

    await tapLabel(tester, 'Oui, je vends des aliments de bétail');
    expect(find.byType(CheckboxListTile), findsNWidgets(16));
    expect(tester.takeException(), isNull);
    final tiles = tester
        .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
        .toList();
    for (final tile in tiles) {
      if (tile.key != const ValueKey('feed-product-Mais')) {
        await tester.ensureVisible(find.byKey(tile.key!));
        await tester.tap(find.byKey(tile.key!));
        await tester.pump();
      }
    }
    expect(tester.takeException(), isNull);

    await tapNext(tester);
    await tapLabel(tester, 'Terminer');
    await tester.pumpAndSettle();

    final products = await productService.loadProducts();
    expect(products, hasLength(1));
    expect(products.single.name, 'Mais');
    expect(products.single.imagePath, isNotNull);
    expect(imageStore.images, contains(products.single.imagePath));
    expect(imageStore.images[products.single.imagePath], isNotEmpty);
  });

  testWidgets('le thème choisi dans l’assistant est appliqué et persistant',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(onCompleted: () async {}),
      ),
    );

    await tapNext(tester);
    await tester.enterText(find.byType(TextField).first, 'Boutique Test');
    await tapNext(tester);
    await tapLabel(tester, 'Passer');
    await tapNext(tester);
    await tapNext(tester);
    await tester.tap(find.byKey(const ValueKey('theme-mode-dark')));
    await tapNext(tester);
    await tapLabel(tester, 'Passer');
    await tapLabel(tester, 'Terminer');
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ThemeController.storageKey), 'dark');
    expect(ThemeController.instance.value, ThemeMode.dark);
  });

  testWidgets('le tutoriel peut être passé et enregistre son drapeau',
      (tester) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: TutorialScreen(onCompleted: () async => completed = true),
      ),
    );

    await tapLabel(tester, 'Passer');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('tutorial_done'), isTrue);
    expect(completed, isTrue);
  });

  testWidgets('les paramètres client activent et désactivent la protection',
      (tester) async {
    final auth = AuthService(edition: Edition.client);
    await tester.pumpWidget(
      MaterialApp(
        home: SecurityPage(
          edition: Edition.client,
          authService: auth,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Boutique');
    await tester.enterText(find.byType(TextField).at(1), '1357');
    await tester.enterText(find.byType(TextField).at(2), '1357');
    await tapLabel(tester, 'Activer le mot de passe');
    expect(await auth.isPasswordEnabled, isTrue);
    expect(await auth.login('Boutique', '1357'), isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    final dialogCodeField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dialogCodeField, '1357');
    expect(
      tester.widget<TextField>(dialogCodeField).controller?.text,
      '1357',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Désactiver'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Le code actuel est incorrect.'), findsNothing);
    expect(await auth.isPasswordEnabled, isFalse);
    expect(
      AppGate.resolve(const AppGateState(
        edition: Edition.client,
        isLicensed: true,
        onboardingDone: true,
        tutorialDone: true,
      )),
      AppGateDestination.principal,
    );
  });

  testWidgets('les paramètres client changent les identifiants protégés',
      (tester) async {
    final auth = AuthService(edition: Edition.client);
    await auth.enablePassword('Boutique', '1357');
    await tester.pumpWidget(
      MaterialApp(
        home: SecurityPage(
          edition: Edition.client,
          authService: auth,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final credentialFields = find.byType(TextFormField);
    await tester.enterText(credentialFields.at(0), '1357');
    await tester.enterText(credentialFields.at(1), 'Boutique2');
    await tester.enterText(credentialFields.at(2), '2468');
    await tester.enterText(credentialFields.at(3), '2468');
    await tapLabel(tester, 'Enregistrer');

    expect(await auth.login('Boutique2', '2468'), isTrue);
    expect(await auth.login('Boutique', '1357'), isFalse);
  });
}
