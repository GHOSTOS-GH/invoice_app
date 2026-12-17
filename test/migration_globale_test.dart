// test/migration_globale_test.dart
// Recette finale — migration globale : un jeu de données de la version
// précédente (factures sans paiements, produits sans prix par défaut,
// réglages sans nouveaux champs, ancienne sauvegarde v2) s'ouvre, se restaure
// et s'affiche avec les mêmes totaux.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/main.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/services/backup_service.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/payment_settings_service.dart';
import 'package:invoice_app/services/product_image_store.dart';
import 'package:invoice_app/services/product_service.dart';
import 'package:invoice_app/utils/constants.dart';
import 'package:invoice_app/utils/formatters.dart';

/// Factures de la version précédente : aucun champ `payments`, aucun id
/// d'article. 4 500 FCFA + 3 000 FCFA = 7 500 FCFA.
const List<Map<String, dynamic>> _legacyInvoices = [
  {
    'id': 'old-1',
    'clientName': 'Awa Ndiaye',
    'createdAt': '2026-01-15T10:00:00.000',
    'items': [
      {'name': 'Riz', 'quantity': 2, 'unitPrice': 1500},
      {'name': 'Huile', 'quantity': 1, 'unitPrice': 2000},
    ],
    'status': 'livree',
    'discount': 500,
    'taxRate': 0,
  },
  {
    'id': 'old-2',
    'clientName': 'Moussa Diallo',
    'createdAt': '2026-01-16T09:00:00.000',
    'items': [
      {'name': 'Sucre', 'quantity': 3, 'unitPrice': 1000},
    ],
    'status': 'enCours',
  },
];

/// Produits de la version précédente : aucun `defaultPrice`.
const List<Map<String, dynamic>> _legacyProducts = [
  {'id': 'p1', 'name': 'Riz', 'category': 'Céréales', 'imagePath': null},
];

/// Réglages de la version précédente : version 2, aucun nouveau champ
/// (ni showPaymentSummary, ni showPaidStamp, ni showAmountInWords).
const Map<String, dynamic> _legacySettings = {
  'version': 2,
  'businessName': 'Ancienne Boutique',
};

const int _expectedTotal = 7500;

String _legacyBackupJson() => jsonEncode({
      'app': 'Gestion de Factures',
      'backupVersion': '2.0',
      'exportedAt': '2026-01-20T10:00:00.000',
      'invoices': _legacyInvoices,
      'products': _legacyProducts,
      'clientNames': ['Awa Ndiaye', 'Moussa Diallo'],
      'productNames': ['Riz', 'Huile', 'Sucre'],
      'productImages': <String, String>{},
      'documentSettings': jsonEncode(_legacySettings),
      // Ni clients, ni paymentSettings : absents de cette version.
    });

Map<String, Object> _legacyPrefs() => {
      Constants.invoicesKey: jsonEncode(_legacyInvoices),
      'products': jsonEncode(_legacyProducts),
      Constants.documentSettingsKey: jsonEncode(_legacySettings),
      'history_client_names': <String>['Awa Ndiaye', 'Moussa Diallo'],
      'history_product_names': <String>['Riz', 'Huile', 'Sucre'],
    };

Future<void> _resetServices() async {
  InvoiceRepository().resetForTests();
  HistoryService.resetCacheForTests();
  ClientService.instance.resetForTests();
  PaymentSettingsService.instance.resetForTests();
}

Future<void> _pumpFrames(WidgetTester tester,
    {int frames = 10, int ms = 80}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

void _checkLegacyData({
  required List<Invoice> invoices,
  required DocumentSettings settings,
  required List<dynamic> products,
}) {
  expect(invoices, hasLength(2));
  final total =
      invoices.fold<int>(0, (sum, invoice) => sum + invoice.payableTotal);
  expect(total, _expectedTotal);
  expect(invoices[0].payableTotal, 4500);
  expect(invoices[1].payableTotal, 3000);
  for (final invoice in invoices) {
    expect(invoice.isPaymentTracked, isFalse);
    expect(invoice.paymentStatus, PaymentStatus.untracked);
    expect(invoice.balance, invoice.payableTotal);
  }
  // Produits sans prix par défaut : relus tels quels, champ nul toléré.
  expect(products, hasLength(1));
  expect(products.single.defaultPrice, isNull);
  // Nouveaux réglages : valeurs par défaut, ancien nom conservé.
  expect(settings.businessName, 'Ancienne Boutique');
  expect(settings.showPaymentSummary, isTrue);
  expect(settings.showPaidStamp, isTrue);
  expect(settings.showAmountInWords, isTrue);
  expect(
    settings.amountInWordsLabel,
    'Arrêtée la présente facture à la somme de',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  setUp(() async {
    await _resetServices();
  });

  testWidgets(
      'jeu de données précédent : l’app s’ouvre et affiche les mêmes totaux',
      (tester) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_legacyPrefs());

    await tester.pumpWidget(const InvoiceApp());
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await _pumpFrames(tester, frames: 4);

    await tester.enterText(find.byType(TextFormField).at(0), 'Admin');
    await tester.enterText(find.byType(TextFormField).at(1), '0000');
    await tester.tap(find.text('Se connecter'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await _pumpFrames(tester, frames: 8);

    await tester.tap(find.text('Historique'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await _pumpFrames(tester, frames: 10);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Awa Ndiaye'), findsWidgets);
    expect(find.textContaining('Moussa Diallo'), findsWidgets);
    expect(find.textContaining(formatCurrency(_expectedTotal)), findsWidgets);
    expect(find.textContaining(formatCurrency(4500)), findsWidgets);
    expect(find.textContaining(formatCurrency(3000)), findsWidgets);

    final settings = await DocumentSettingsService.instance.loadSettings();
    final products = await ProductService().loadProducts();
    final clients = ClientService.instance;
    if (!clients.isLoaded) await clients.load();
    final paymentSettings =
        await PaymentSettingsService.instance.loadSettings();
    _checkLegacyData(
      invoices: InvoiceRepository().invoices,
      settings: settings,
      products: products,
    );
    expect(clients.clients, isEmpty);
    expect(paymentSettings, PaymentSettings.defaults());
  });

  testWidgets(
      'ancienne sauvegarde v2 : se restaure et affiche les mêmes totaux',
      (tester) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    late Directory temp;
    DocumentSettings? restoredSettings;
    await tester.runAsync(() async {
      temp = await Directory.systemTemp.createTemp('invoice_migration_');
      final backup = BackupService(
        imageStore: ProductImageStore(documentsDirectory: () async => temp),
        documentsDirectory: () async => temp,
      );
      final result = await backup.restoreFromJson(_legacyBackupJson());
      expect(result.invoiceCount, 2);
      expect(result.productCount, 1);
      expect(result.clientCount, 2);
      await InvoiceRepository().load();
      await ClientService.instance.load();
      await PaymentSettingsService.instance.loadSettings();
      restoredSettings = await DocumentSettingsService.instance.loadSettings();
    });
    addTearDown(() {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    expect(restoredSettings, isNotNull);

    await tester.pumpWidget(
      MaterialApp(home: HistoryScreen(onInvoiceUpdated: () {})),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await _pumpFrames(tester, frames: 10);
    expect(find.textContaining(formatCurrency(_expectedTotal)), findsWidgets);
    expect(find.textContaining('Awa Ndiaye'), findsWidgets);

    final products = await ProductService().loadProducts();
    _checkLegacyData(
      invoices: InvoiceRepository().invoices,
      settings: restoredSettings!,
      products: products,
    );
    expect(ClientService.instance.clients, isEmpty);
    expect(
      await PaymentSettingsService.instance.loadSettings(),
      PaymentSettings.defaults(),
    );
  });
}
