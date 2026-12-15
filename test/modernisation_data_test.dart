// Tests des données : migration des réglages, sauvegarde/restauration des
// nouveautés, CSV des paiements et écriture groupée atomique.

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/models/client.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/services/backup_service.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/payment_settings_service.dart';

Invoice _invoice(String id, {List<Payment>? payments}) => Invoice(
      id: id,
      clientName: 'Awa Ndiaye',
      createdAt: DateTime(2026, 10, 12, 9, 30),
      items: [InvoiceItem(name: 'Article', quantity: 1, unitPrice: 10000)],
      payments: payments,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('fr_FR', null);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    InvoiceRepository().resetForTests();
    HistoryService.resetCacheForTests();
    ClientService.instance.resetForTests();
    PaymentSettingsService.instance.resetForTests();
  });

  group('DocumentSettings : montant en lettres et tampon', () {
    test('valeurs par défaut', () {
      const settings = DocumentSettings();
      expect(settings.showPaymentSummary, isTrue);
      expect(settings.showPaidStamp, isTrue);
      expect(settings.showAmountInWords, isTrue);
      expect(
        settings.amountInWordsLabel,
        'Arrêtée la présente facture à la somme de',
      );
    });

    test('ancien JSON sans les nouveaux champs : valeurs par défaut', () {
      final migrated = DocumentSettings.fromJson(const <String, dynamic>{
        'version': 2,
        'businessName': 'Ancienne Boutique',
      });
      expect(migrated.businessName, 'Ancienne Boutique');
      expect(migrated.showPaymentSummary, isTrue);
      expect(migrated.showPaidStamp, isTrue);
      expect(migrated.showAmountInWords, isTrue);
      expect(
        migrated.amountInWordsLabel,
        'Arrêtée la présente facture à la somme de',
      );
    });

    test('aller-retour JSON des nouveaux champs', () {
      const settings = DocumentSettings(
        showPaymentSummary: false,
        showPaidStamp: false,
        showAmountInWords: false,
        amountInWordsLabel: 'Total en lettres',
      );
      final restored = DocumentSettings.fromJson(settings.toJson());
      expect(restored.showPaymentSummary, isFalse);
      expect(restored.showPaidStamp, isFalse);
      expect(restored.showAmountInWords, isFalse);
      expect(restored.amountInWordsLabel, 'Total en lettres');
    });
  });

  group('CSV des factures avec paiements', () {
    test('colonnes Payé, Reste, Statut de paiement', () {
      final invoices = [
        _invoice('inv-untracked'),
        _invoice('inv-unpaid', payments: const []),
        _invoice('inv-partial', payments: [
          Payment(
            amount: 4000,
            date: DateTime(2026, 10, 12),
            method: PaymentMethod.wave,
          ),
        ]),
        _invoice('inv-paid', payments: [
          Payment(
            amount: 10000,
            date: DateTime(2026, 10, 12),
            method: PaymentMethod.especes,
          ),
        ]),
      ];
      final lines = BackupService().invoicesToCsv(invoices).split('\r\n');
      expect(
        lines.first,
        contains('Total à payer;Payé;Reste;Statut de paiement;Notes'),
      );
      // Non suivie : Payé et Reste vides, statut « Non suivie ».
      expect(lines[1], endsWith(';10000;;;Non suivie;'));
      // Suivie vide : impayée.
      expect(lines[2], endsWith(';10000;0;10000;Impayée;'));
      // Acompte.
      expect(lines[3], endsWith(';10000;4000;6000;Acompte;'));
      // Payée.
      expect(lines[4], endsWith(';10000;10000;0;Payée;'));
    });
  });

  group('Sauvegarde JSON : nouveautés et anciennes sauvegardes', () {
    test('aller-retour : paiements, clients et réglages de paiement', () async {
      await InvoiceRepository().replaceAll([
        _invoice('inv-paid', payments: [
          Payment(
            amount: 10000,
            date: DateTime(2026, 10, 12),
            method: PaymentMethod.orangeMoney,
            note: 'Complet',
          ),
        ]),
      ]);
      await ClientService.instance.saveInfo(
        'Awa Ndiaye',
        phone: '77 123 45 67',
        address: 'Dakar',
        note: 'Cliente fidèle',
      );
      await ClientService.instance.setSpecialPrice('Awa Ndiaye', 'Riz', 9000);
      await PaymentSettingsService.instance.saveSettings(
        PaymentSettings(
          trackNewInvoices: false,
          enabledMethods: {PaymentMethod.wave, PaymentMethod.especes},
          defaultMethod: PaymentMethod.wave,
          reminderTemplate: 'Rappel {client}',
        ),
      );

      final json = await BackupService().createBackupJson();
      expect(json, contains('"payments"'));
      expect(json, contains('"clients"'));
      expect(json, contains('"paymentSettings"'));

      // Appareil vide.
      SharedPreferences.setMockInitialValues({});
      InvoiceRepository().resetForTests();
      HistoryService.resetCacheForTests();
      ClientService.instance.resetForTests();
      PaymentSettingsService.instance.resetForTests();

      await BackupService().restoreFromJson(json);
      await InvoiceRepository().load();
      await ClientService.instance.load();
      final restoredSettings =
          await PaymentSettingsService.instance.loadSettings();

      final invoice = InvoiceRepository().invoices.single;
      expect(invoice.isPaymentTracked, isTrue);
      expect(invoice.paidTotal, 10000);
      expect(invoice.payments!.single.method, PaymentMethod.orangeMoney);
      expect(invoice.payments!.single.note, 'Complet');

      final client = ClientService.instance.findByName('awa ndiaye');
      expect(client, isNotNull);
      expect(client!.phone, '77 123 45 67');
      expect(client.address, 'Dakar');
      expect(client.note, 'Cliente fidèle');
      expect(ClientService.instance.specialPriceFor('Awa Ndiaye', 'Riz'), 9000);

      expect(restoredSettings.trackNewInvoices, isFalse);
      expect(
        restoredSettings.enabledMethods,
        {PaymentMethod.wave, PaymentMethod.especes},
      );
      expect(restoredSettings.defaultMethod, PaymentMethod.wave);
      expect(restoredSettings.reminderTemplate, 'Rappel {client}');
    });

    test('ancienne sauvegarde sans clients ni réglages : restauration OK',
        () async {
      const oldBackup = '{"backupVersion":"2.0","exportedAt":"2026-01-01T10:00:00.000",'
          '"invoices":[{"id":"old-1","clientName":"Ancien Client",'
          '"createdAt":"2025-05-01T10:00:00.000","items":[{"name":"Article",'
          '"quantity":1,"unitPrice":5000}],"status":"enCours"}],'
          '"clientNames":["Ancien Client"],"productNames":[],"products":[]}';

      await ClientService.instance.saveInfo('Fiche Existante', phone: '770000000');
      await BackupService().restoreFromJson(oldBackup);

      await InvoiceRepository().load();
      final invoice = InvoiceRepository().invoices.single;
      expect(invoice.isPaymentTracked, isFalse);
      expect(invoice.paymentStatus, PaymentStatus.untracked);
      // Fiches : une ancienne sauvegarde sans clé clients n'en restaure aucune.
      await ClientService.instance.load();
      expect(ClientService.instance.clients, isEmpty);
      // Réglages absents : valeurs par défaut.
      final settings =
          await PaymentSettingsService.instance.loadSettings();
      expect(settings, PaymentSettings.defaults());
    });

    test('client JSON sans specialPrices lu par le service', () async {
      SharedPreferences.setMockInitialValues({
        'clients':
            '[{"id":"c1","name":"Moussa","phone":"771234567"}]',
      });
      await ClientService.instance.load();
      final client = ClientService.instance.findByName('Moussa');
      expect(client, isNotNull);
      expect(client!.specialPrices, isEmpty);
      expect(client.id, 'c1');
      expect(client.phone, '771234567');
    });
  });

  group('InvoiceRepository.updateMany', () {
    test('une seule notification et une seule écriture', () async {
      await InvoiceRepository().replaceAll([
        _invoice('a', payments: const []),
        _invoice('b', payments: const []),
        _invoice('c', payments: const []),
      ]);
      var notifications = 0;
      void listener() => notifications++;
      InvoiceRepository().addListener(listener);
      addTearDown(() => InvoiceRepository().removeListener(listener));

      final updated = [
        _invoice('a', payments: [
          Payment(
            amount: 1000,
            date: DateTime(2026, 10, 12),
            method: PaymentMethod.especes,
          ),
        ]),
        _invoice('b', payments: [
          Payment(
            amount: 2000,
            date: DateTime(2026, 10, 12),
            method: PaymentMethod.wave,
          ),
        ]),
      ];
      await InvoiceRepository().updateMany(updated);
      expect(notifications, 1);
      expect(InvoiceRepository().invoices.length, 3);
      expect(
        InvoiceRepository().invoices.firstWhere((i) => i.id == 'a').paidTotal,
        1000,
      );
      expect(
        InvoiceRepository().invoices.firstWhere((i) => i.id == 'b').paidTotal,
        2000,
      );
      expect(
        InvoiceRepository().invoices.firstWhere((i) => i.id == 'c').isPaymentTracked,
        isTrue,
      );
    });
  });

  test('Client.copyWith garde les champs non fournis', () {
    final client = Client.fromJson(const {
      'id': 'c1',
      'name': 'Awa',
      'phone': '771234567',
      'specialPrices': {'riz': 1200},
    });
    final updated = client.copyWith(note: 'VIP');
    expect(updated.phone, '771234567');
    expect(updated.specialPrices, {'riz': 1200});
    expect(updated.note, 'VIP');
    final cleared = client.copyWith(phone: null);
    expect(cleared.phone, isNull);
  });
}
