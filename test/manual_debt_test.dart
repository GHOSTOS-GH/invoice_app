// Tests des créances manuelles (lot 5) : modèle, service, sauvegarde,
// fusion avec les factures, encaissement mixte, fiche client et interface.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/models/manual_debt.dart';
import 'package:invoice_app/screens/client_detail_screen.dart';
import 'package:invoice_app/screens/debts_screen.dart';
import 'package:invoice_app/services/backup_service.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/contact_launcher.dart';
import 'package:invoice_app/services/debt_service.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/manual_debt_service.dart';
import 'package:invoice_app/services/payment_settings_service.dart';
import 'package:invoice_app/services/product_image_store.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/utils/formatters.dart';
import 'package:invoice_app/widgets/ui/app_card.dart';

Invoice _invoice(
  String id, {
  String client = 'Awa Ndiaye',
  int price = 5000,
  List<Payment>? payments,
  DateTime? createdAt,
}) =>
    Invoice(
      id: id,
      clientName: client,
      createdAt: createdAt ?? DateTime.now(),
      items: [InvoiceItem(name: 'Article', quantity: 1, unitPrice: price)],
      payments: payments,
    );

Widget _app(Widget home, {bool scaled = false}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light,
      home: scaled
          ? MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 760),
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

Future<void> _seed(
  WidgetTester tester, {
  required List<Invoice> invoices,
  List<ManualDebt> manualDebts = const [],
  String? clientPhone,
}) async {
  SharedPreferences.setMockInitialValues({});
  HistoryService.resetCacheForTests();
  ClientService.instance.resetForTests();
  PaymentSettingsService.instance.resetForTests();
  await tester.runAsync(() async {
    InvoiceRepository().resetForTests();
    await ManualDebtService.instance.clearForTests();
    await ManualDebtService.instance.load();
    await InvoiceRepository().load();
    await InvoiceRepository().replaceAll(invoices);
    await ClientService.instance.load();
    if (clientPhone != null) {
      await ClientService.instance
          .saveInfo('Awa Ndiaye', phone: clientPhone);
    }
    await ManualDebtService.instance.replaceAll(manualDebts);
    await PaymentSettingsService.instance.loadSettings();
    await DocumentSettingsService.instance.loadSettings();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ManualDebt et ManualDebtService', () {
    test('création, validation, solde et persistance', () async {
      final service = ManualDebtService.instance;
      await service.clearForTests();
      await service.load();
      expect(service.debts, isEmpty);

      await expectLater(
        service.create(clientName: '  ', amount: 1000),
        throwsArgumentError,
      );
      await expectLater(
        service.create(clientName: 'Awa', amount: 0),
        throwsArgumentError,
      );

      final debt = await service.create(
        clientName: ' Awa Ndiaye ',
        amount: 5000,
        note: 'Transport',
        invoiceId: 'inv-123456',
        createdAt: DateTime(2026, 12, 1),
      );
      expect(debt.id, isNotEmpty);
      expect(debt.clientName, 'Awa Ndiaye');
      expect(debt.balance, 5000);

      final updated = debt.copyWith(payments: [
        Payment(
          amount: 2000,
          date: DateTime(2026, 12, 2),
          method: PaymentMethod.especes,
        ),
      ]);
      await service.updateAll([updated]);
      expect(service.debts.single.balance, 3000);
      expect(service.debts.single.paidTotal, 2000);

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('manual_debts');
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as List<dynamic>;
      expect(decoded.single['invoiceId'], 'inv-123456');
      expect(decoded.single['amount'], 5000);

      await service.clearForTests();
      await service.load();
      expect(service.debts, isEmpty);
      await service.replaceAll([updated]);
      expect(service.debts.single.balance, 3000);
    });

    test('fromJson tolère les paiements absents et les montants flottants',
        () {
      final debt = ManualDebt.fromJson(const {
        'clientName': 'Moussa',
        'amount': 1500.4,
        'createdAt': '2026-12-03T10:00:00.000',
      });
      expect(debt.amount, 1500);
      expect(debt.payments, isEmpty);
      expect(debt.invoiceId, isNull);
      expect(debt.balance, 1500);
    });

    test('suppression : la facture référencée est conservée', () async {
      await InvoiceRepository().replaceAll([
        _invoice('inv-conservee', price: 4000, payments: const []),
      ]);
      final service = ManualDebtService.instance;
      await service.clearForTests();
      await service.load();
      final debt = await service.create(
        clientName: 'Awa Ndiaye',
        amount: 2000,
        invoiceId: 'inv-conservee',
      );
      await service.delete(debt.id);
      expect(service.debts, isEmpty);
      expect(InvoiceRepository().invoices.single.id, 'inv-conservee');
    });
  });

  group('DebtService : fusion et répartition mixte', () {
    test('fusion par client avec normalizeKey et CSV', () {
      final invoice = _invoice(
        'inv-123456',
        client: 'Awa Ndiaye',
        price: 5000,
        payments: const [],
        createdAt: DateTime(2026, 1, 10),
      );
      final older = ManualDebt(
        id: 'md-older',
        clientName: ' awa   ndiaye ',
        amount: 3000,
        createdAt: DateTime(2026, 1, 5),
      );
      final other = ManualDebt(
        id: 'md-other',
        clientName: 'Moussa',
        amount: 2000,
        createdAt: DateTime(2026, 1, 8),
      );
      final rows = DebtService.byClient(
        [invoice],
        manualDebts: [older, other],
      );
      expect(rows, hasLength(2));
      final awa = rows.firstWhere((c) => c.name == 'Awa Ndiaye');
      expect(awa.totalDue, 8000);
      expect(awa.invoiceCount, 1);
      expect(awa.manualDebtCount, 1);
      expect(awa.debtCount, 2);
      expect(awa.oldestDate, DateTime(2026, 1, 5));

      final moussa = rows.firstWhere((c) => c.name == 'Moussa');
      expect(moussa.totalDue, 2000);
      expect(moussa.invoiceCount, 0);
      expect(moussa.manualDebtCount, 1);

      final csv = DebtService.debtsToCsv(
        DebtService.byAmount(rows),
        DateTime(2026, 2, 1),
      );
      expect(csv, contains('Client;Solde;Nombre de factures'));
      expect(csv, contains('Awa Ndiaye;8000;2;05/01/2026;27'));
      expect(csv, contains('Moussa;2000;1;08/01/2026;24'));
    });

    test('répartition mixte plus ancienne d’abord et trop-perçu refusé', () {
      final invoice = _invoice(
        'inv-123456',
        price: 5000,
        payments: const [],
        createdAt: DateTime(2026, 1, 10),
      );
      final oldestManual = ManualDebt(
        id: 'md-old',
        clientName: 'Awa Ndiaye',
        amount: 3000,
        createdAt: DateTime(2026, 1, 5),
      );
      final recentManual = ManualDebt(
        id: 'md-recent',
        clientName: 'Awa Ndiaye',
        amount: 2000,
        createdAt: DateTime(2026, 1, 20),
      );
      final result = DebtService.allocateMixed(
        invoices: [invoice],
        manualDebts: [oldestManual, recentManual],
        amount: 7000,
        method: PaymentMethod.wave,
        date: DateTime(2026, 2, 1),
      );
      expect(result.error, isNull);
      expect(result.allocations, hasLength(2));
      expect(result.allocations[0].isManual, isTrue);
      expect(result.allocations[0].manualDebt!.id, 'md-old');
      expect(result.allocations[0].applied, 3000);
      expect(result.allocations[0].paid, isTrue);
      expect(result.updatedManualDebts.single.paidTotal, 3000);
      expect(result.allocations[1].invoice!.id, 'inv-123456');
      expect(result.allocations[1].applied, 4000);
      expect(result.allocations[1].newBalance, 1000);
      expect(result.updatedInvoices.single.balance, 1000);

      expect(
        DebtService.allocateMixed(
          invoices: [invoice],
          manualDebts: [oldestManual, recentManual],
          amount: 10001,
          method: PaymentMethod.especes,
        ).error,
        contains('dépasse le solde total'),
      );
      expect(
        DebtService.allocateMixed(
          invoices: [invoice],
          manualDebts: [oldestManual, recentManual],
          amount: 0,
          method: PaymentMethod.especes,
        ).error,
        isNotNull,
      );
    });
  });

  group('Sauvegarde v2 : manual_debts', () {
    test('aller-retour avec créance et paiements', () async {
      final temp = await Directory.systemTemp.createTemp('invoice_md_backup_');
      addTearDown(() => temp.delete(recursive: true));
      final store = ProductImageStore(documentsDirectory: () async => temp);
      final backup = BackupService(
        imageStore: store,
        documentsDirectory: () async => temp,
      );
      final service = ManualDebtService.instance;
      await service.clearForTests();
      await service.load();
      final debt = await service.create(
        clientName: 'Awa Ndiaye',
        amount: 5000,
        note: 'Crédit',
        invoiceId: 'inv-1',
        createdAt: DateTime(2026, 12, 1),
      );
      await service.updateAll([
        debt.copyWith(payments: [
          Payment(
            amount: 1200,
            date: DateTime(2026, 12, 2),
            method: PaymentMethod.orangeMoney,
          ),
        ]),
      ]);

      final json = await backup.createBackupJson();
      expect(json, contains('"manualDebts"'));
      expect(json, contains('"note": "Crédit"'));
      expect(json, contains('"invoiceId": "inv-1"'));

      SharedPreferences.setMockInitialValues({});
      await service.clearForTests();
      await service.load();
      expect(service.debts, isEmpty);

      final result = await backup.restoreFromJson(json);
      expect(result.manualDebtCount, 1);
      expect(service.debts, hasLength(1));
      expect(service.debts.single.clientName, 'Awa Ndiaye');
      expect(service.debts.single.amount, 5000);
      expect(service.debts.single.balance, 3800);
      expect(service.debts.single.invoiceId, 'inv-1');
      expect(
        service.debts.single.payments.single.method,
        PaymentMethod.orangeMoney,
      );
    });

    test('ancienne sauvegarde sans manual_debts = aucune créance', () async {
      final temp = await Directory.systemTemp.createTemp('invoice_md_old_');
      addTearDown(() => temp.delete(recursive: true));
      final store = ProductImageStore(documentsDirectory: () async => temp);
      final backup = BackupService(
        imageStore: store,
        documentsDirectory: () async => temp,
      );
      final service = ManualDebtService.instance;
      await service.clearForTests();
      await service.load();
      await service.create(clientName: 'Awa', amount: 3000);

      final legacy = jsonEncode({
        'app': 'Gestion de Factures',
        'backupVersion': '2.0',
        'exportedAt': '2026-01-20T10:00:00.000',
        'invoices': <dynamic>[],
        'products': <dynamic>[],
        'clientNames': <dynamic>[],
        'productNames': <dynamic>[],
        'productImages': <String, String>{},
        'documentSettings': jsonEncode({'version': 2}),
      });
      expect(backup.decodeBackup(legacy).manualDebtCount, 0);
      final result = await backup.restoreFromJson(legacy);
      expect(result.manualDebtCount, 0);
      expect(service.debts, isEmpty);
    });
  });

  group('Écran Dettes : créances manuelles', () {
    testWidgets('création sans erreur, avec facture liée, fusion et suppression',
        (tester) async {
      final old = DateTime.now().subtract(const Duration(days: 40));
      await _seed(
        tester,
        invoices: [
          _invoice(
            'inv-123456',
            client: 'Awa Ndiaye',
            price: 5000,
            payments: const [],
            createdAt: old,
          ),
        ],
      );
      tester.view.physicalSize = const Size(600, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(const DebtsScreen()));
      await _settle(tester);
      expect(find.text('Awa Ndiaye'), findsOneWidget);
      expect(find.text('Ajouter une dette'), findsOneWidget);

      // Créance sans facture liée pour un autre client.
      await _tapAsync(tester, find.text('Ajouter une dette'));
      expect(find.text('Ajouter une dette'), findsWidgets);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nom du client'),
        'Moussa',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Montant (FCFA)'),
        '2500',
      );
      await _tapAsync(tester, find.text('Enregistrer la dette'));
      expect(
        ManualDebtService.instance.debts
            .any((d) => d.clientName == 'Moussa' && d.amount == 2500),
        isTrue,
      );

      // Créance avec facture existante liée via la recherche.
      await _tapAsync(tester, find.text('Ajouter une dette'));
      await _tapAsync(tester, find.text('Enregistrer la dette'));
      expect(find.text('Nom du client obligatoire'), findsOneWidget);
      expect(
        find.text('Montant obligatoire (entier supérieur à 0)'),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nom du client'),
        'AWA NDIAYE',
      );
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, 'Montant (FCFA)'),
        '3000',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Note (optionnel)'),
        'Transport',
      );
      await tester.pump();
      final candidate = find.textContaining('#123456');
      expect(candidate, findsWidgets);
      await tester.tap(candidate.first);
      await tester.pump();
      await _tapAsync(tester, find.text('Enregistrer la dette'));

      final linked = ManualDebtService.instance.debts
          .firstWhere((d) => d.invoiceId == 'inv-123456');
      expect(linked.clientName, 'AWA NDIAYE');
      expect(linked.amount, 3000);
      expect(linked.note, 'Transport');

      // Vue Par client : fusion avec la facture du même client.
      await _settle(tester);
      expect(find.textContaining('1 facture · 1 créance'), findsOneWidget);
      expect(find.text(formatCurrency(8000)), findsWidgets);

      // Vue Par facture : badge « Manuelle » et trace de la facture liée.
      await tester.tap(find.text('Par facture'));
      await _settle(tester);
      expect(find.text('Manuelle'), findsNWidgets(2));
      expect(find.textContaining('Liée à la facture #123456'), findsOneWidget);
      expect(find.textContaining('Transport'), findsOneWidget);

      Finder deleteLinked() => find.descendant(
            of: find.ancestor(
              of: find.textContaining('Transport'),
              matching: find.byType(AppCard),
            ),
            matching: find.byTooltip('Supprimer la créance'),
          );

      // Suppression annulée : rien ne change.
      await tester.tap(deleteLinked());
      await _settle(tester);
      expect(find.text('Supprimer cette créance manuelle ?'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await _settle(tester);
      expect(ManualDebtService.instance.debts, hasLength(2));

      // Suppression confirmée : la facture liée est conservée.
      await tester.tap(deleteLinked());
      await _settle(tester);
      await _tapAsync(tester, find.text('Supprimer'));
      expect(
        ManualDebtService.instance.debts
            .any((d) => d.invoiceId == 'inv-123456'),
        isFalse,
      );
      expect(InvoiceRepository().invoices.single.id, 'inv-123456');
    });

    testWidgets('encaissement mixte, CSV, rappel et fiche client',
        (tester) async {
      final invoiceDate = DateTime.now().subtract(const Duration(days: 40));
      final manualDate = DateTime.now().subtract(const Duration(days: 45));
      await _seed(
        tester,
        invoices: [
          _invoice(
            'inv-aaa111',
            client: 'Awa Ndiaye',
            price: 5000,
            payments: const [],
            createdAt: invoiceDate,
          ),
        ],
        manualDebts: [
          ManualDebt(
            id: 'md-000001',
            clientName: 'Awa Ndiaye',
            amount: 3000,
            note: 'Transport',
            createdAt: manualDate,
          ),
        ],
        clientPhone: '771234567',
      );
      final csvs = <String>[];
      final uris = <Uri>[];
      final launcher = ContactLauncher(opener: (uri) async {
        uris.add(uri);
        return true;
      });
      tester.view.physicalSize = const Size(600, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(DebtsScreen(
        contactLauncher: launcher,
        csvSharer: (csv) async => csvs.add(csv),
      )));
      await _settle(tester);
      expect(find.text(formatCurrency(8000)), findsWidgets);

      // Export CSV homogène.
      await tester.tap(find.byTooltip('Exporter en CSV'));
      await _settle(tester);
      expect(csvs.single, contains('Awa Ndiaye;8000;2;'));
      expect(
        csvs.single,
        contains(DateFormat('dd/MM/yyyy', 'fr_FR').format(manualDate)),
      );

      // Rappel WhatsApp : montant, nombre et référence de créance.
      await _tapAsync(tester, find.text('Rappel WhatsApp'));
      expect(find.text('Rappel WhatsApp'), findsWidgets);
      expect(find.textContaining('Manuelle #'), findsOneWidget);
      expect(find.textContaining('#aaa111'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await _settle(tester);
      expect(uris, isEmpty);

      // Encaissement mixte : la créance la plus ancienne est soldée d'abord.
      await _tapAsync(tester, find.text('Encaisser'));
      final amountField = find.widgetWithText(TextField, 'Montant (FCFA)');
      expect(tester.widget<TextField>(amountField).controller!.text, '8000');
      await tester.enterText(amountField, '6000');
      await tester.pump();
      expect(find.textContaining('Manuelle #000001'), findsOneWidget);
      expect(find.textContaining('→ soldée'), findsOneWidget);
      expect(find.textContaining('#aaa111 : 3 000 → reste 2 000'), findsOneWidget);
      await _tapAsync(tester, find.text('Enregistrer le paiement'));

      expect(InvoiceRepository().invoices.single.balance, 2000);
      expect(ManualDebtService.instance.debts.single.balance, 0);
      expect(
        ManualDebtService.instance.debts.single.payments.single.amount,
        3000,
      );

      // ANNULER restaure facture et créance.
      expect(find.text('ANNULER'), findsOneWidget);
      await tester.tap(find.text('ANNULER'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      expect(InvoiceRepository().invoices.single.balance, 5000);
      expect(ManualDebtService.instance.debts.single.balance, 3000);
      expect(ManualDebtService.instance.debts.single.payments, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      await _settle(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await _settle(tester);

      // Fiche client : solde dû inclut la créance + onglet dédié.
      await tester.pumpWidget(_app(
        const ClientDetailScreen(clientName: 'Awa Ndiaye'),
      ));
      await _settle(tester);
      expect(find.text('Solde dû'), findsOneWidget);
      expect(find.text(formatCurrency(8000)), findsWidgets);
      expect(find.text('Créances'), findsOneWidget);
      await tester.tap(find.text('Créances'));
      await _settle(tester);
      expect(find.text('Manuelle'), findsOneWidget);
      expect(find.textContaining('Transport'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await _settle(tester);
    });

    for (final edition in [Edition.admin, Edition.client]) {
      testWidgets('320 dp / 1.3 : Dettes et fiche client ${edition.name}',
          (tester) async {
        Edition.debugOverride = edition;
        addTearDown(Edition.resetOverride);
        await _seed(
          tester,
          invoices: [
            _invoice(
              'inv-resp',
              price: 5000,
              payments: const [],
              createdAt: DateTime.now().subtract(const Duration(days: 35)),
            ),
          ],
          manualDebts: [
            ManualDebt(
              id: 'md-resp',
              clientName: 'Awa Ndiaye',
              amount: 4000,
              note: 'Note assez longue pour vérifier le retour à la ligne',
              createdAt: DateTime.now().subtract(const Duration(days: 40)),
            ),
          ],
        );
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_app(const DebtsScreen(), scaled: true));
        await _settle(tester);
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await tester.pumpAndSettle();
        await _settle(tester);
        expect(find.textContaining('1 créance'), findsOneWidget);
        await tester.drag(find.byType(ListView), const Offset(0, 600));
        await tester.pumpAndSettle();
        await _settle(tester);
        await tester.ensureVisible(find.text('Par facture'));
        await tester.tap(find.text('Par facture'));
        await _settle(tester);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _app(const ClientDetailScreen(clientName: 'Awa Ndiaye'),
              scaled: true),
        );
        await _settle(tester);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Créances'));
        await tester.tap(find.text('Créances'));
        await _settle(tester);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester);
      });
    }
  });
}
