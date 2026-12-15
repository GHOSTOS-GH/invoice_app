// Tests des dettes : calcul, tris, répartition et rappels.

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/services/debt_service.dart';

Invoice _inv(
  String id, {
  required String client,
  required int price,
  required DateTime createdAt,
  List<Payment>? payments,
  InvoiceStatus status = InvoiceStatus.enCours,
}) =>
    Invoice(
      id: id,
      clientName: client,
      createdAt: createdAt,
      items: [InvoiceItem(name: 'Article', quantity: 1, unitPrice: price)],
      payments: payments,
      status: status,
    );

Payment _p(int amount) => Payment(
      amount: amount,
      date: DateTime(2026, 12, 1),
      method: PaymentMethod.especes,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  final now = DateTime(2026, 12, 15);

  group('Calcul des dettes', () {
    test('suivies avec solde > 0 uniquement, archivées incluses', () {
      final invoices = [
        _inv('a', client: 'Awa', price: 10000, createdAt: DateTime(2026, 11, 1),
            payments: []),
        _inv('b', client: 'Awa', price: 5000, createdAt: DateTime(2026, 11, 10),
            payments: [_p(5000)]), // soldée
        _inv('c', client: 'Moussa', price: 8000,
            createdAt: DateTime(2026, 10, 1), payments: [_p(2000)]),
        _inv('d', client: 'Fatou', price: 7000,
            createdAt: DateTime(2026, 9, 1),
            status: InvoiceStatus.archivee, payments: []),
        // Non suivie : jamais comptée comme dette.
        _inv('e', client: 'Ancien', price: 9000,
            createdAt: DateTime(2026, 1, 1)),
      ];
      final debts = DebtService.debtInvoices(invoices);
      expect(debts.map((i) => i.id), ['a', 'c', 'd']);

      final clients = DebtService.byClient(debts);
      expect(clients.length, 3);
      final awa = clients.firstWhere((c) => c.name == 'Awa');
      expect(awa.totalDue, 10000);
      expect(awa.invoiceCount, 1);
      final moussa = clients.firstWhere((c) => c.name == 'Moussa');
      expect(moussa.totalDue, 6000);
      final fatou = clients.firstWhere((c) => c.name == 'Fatou');
      expect(fatou.totalDue, 7000);
      expect(clients.any((c) => c.name == 'Ancien'), isFalse);
    });

    test('tris par montant et par ancienneté', () {
      final invoices = [
        _inv('a', client: 'Awa', price: 5000, createdAt: DateTime(2026, 11, 1),
            payments: []),
        _inv('b', client: 'Moussa', price: 9000,
            createdAt: DateTime(2026, 10, 1), payments: []),
        _inv('c', client: 'Fatou', price: 7000,
            createdAt: DateTime(2026, 9, 1), payments: []),
      ];
      final clients = DebtService.byClient(invoices);
      expect(DebtService.byAmount(clients).map((c) => c.name),
          ['Moussa', 'Fatou', 'Awa']);
      expect(DebtService.byAge(clients).map((c) => c.name),
          ['Fatou', 'Moussa', 'Awa']);
      expect(clients.firstWhere((c) => c.name == 'Fatou').ageInDays(now), 105);
      expect(DebtService.isOverdue(invoices[0], DateTime(2026, 11, 20)),
          isFalse);
      expect(DebtService.isOverdue(invoices[2], DateTime(2026, 11, 20)),
          isTrue);
    });
  });

  group('Répartition des encaissements', () {
    final invoices = [
      _inv('inv-123456', client: 'Awa', price: 5000,
          createdAt: DateTime(2026, 10, 1), payments: []),
      _inv('inv-123789', client: 'Awa', price: 6500,
          createdAt: DateTime(2026, 11, 1), payments: [_p(3000)]),
    ];

    test('répartition exacte : plus ancienne d’abord', () {
      final result = DebtService.allocate(
        invoices: invoices,
        amount: 7500,
        method: PaymentMethod.wave,
        date: now,
        note: 'Versement',
      );
      expect(result.error, isNull);
      expect(result.allocations.length, 2);
      expect(result.allocations[0].reference, '#123456');
      expect(result.allocations[0].applied, 5000);
      expect(result.allocations[0].paid, isTrue);
      expect(result.allocations[1].reference, '#123789');
      expect(result.allocations[1].applied, 2500);
      expect(result.allocations[1].newBalance, 1000);
      expect(result.updatedInvoices.length, 2);
      expect(result.updatedInvoices[0].balance, 0);
      expect(result.updatedInvoices[0].paymentStatus, PaymentStatus.paid);
      expect(result.updatedInvoices[1].balance, 1000);
      expect(result.updatedInvoices[1].paymentStatus, PaymentStatus.partial);
      // Un seul paiement ajouté par facture touchée.
      expect(result.updatedInvoices[0].payments!.length, 1);
      expect(result.updatedInvoices[1].payments!.length, 2);
      // Les factures d'origine ne sont pas modifiées.
      expect(invoices[0].balance, 5000);
    });

    test('répartition partielle', () {
      final result = DebtService.allocate(
        invoices: invoices,
        amount: 2000,
        method: PaymentMethod.especes,
      );
      expect(result.error, isNull);
      expect(result.allocations.length, 1);
      expect(result.allocations.first.newBalance, 3000);
      expect(result.updatedInvoices.length, 1);
      expect(result.updatedInvoices.first.balance, 3000);
    });

    test('trop-perçu refusé et montant nul refusé', () {
      final tooMuch = DebtService.allocate(
        invoices: invoices,
        amount: 8501,
        method: PaymentMethod.especes,
      );
      expect(tooMuch.error, contains('dépasse'));
      expect(tooMuch.updatedInvoices, isEmpty);
      final zero = DebtService.allocate(
        invoices: invoices,
        amount: 0,
        method: PaymentMethod.especes,
      );
      expect(zero.error, isNotNull);
      expect(zero.updatedInvoices, isEmpty);
      final exact = DebtService.allocate(
        invoices: invoices,
        amount: 8500,
        method: PaymentMethod.especes,
      );
      expect(exact.error, isNull);
      expect(exact.updatedInvoices.every((i) => i.balance == 0), isTrue);
    });
  });

  group('Rappel WhatsApp', () {
    test('variables remplacées', () {
      const template =
          'Bonjour {client}, reste {montant} FCFA pour {nombre} facture(s) '
          '({refs}). — {boutique}';
      final message = DebtService.buildReminder(
        template: template,
        client: 'Awa',
        amount: 7500,
        count: 2,
        references: ['#123456', '#123789'],
        shopName: 'Boutique Test',
      );
      expect(
        message,
        'Bonjour Awa, reste 7 500 FCFA pour 2 facture(s) (#123456, #123789). '
        '— Boutique Test',
      );
    });
  });

  group('CSV des dettes', () {
    test('en-tête et lignes', () {
      final clients = [
        DebtClient(
          name: 'Awa; Ndiaye',
          totalDue: 7500,
          invoiceCount: 2,
          oldestDate: DateTime(2026, 10, 1),
        ),
        DebtClient(
          name: 'Moussa',
          totalDue: 6000,
          invoiceCount: 1,
          oldestDate: DateTime(2026, 12, 10),
        ),
      ];
      final csv = DebtService.debtsToCsv(clients, now);
      final lines = csv.split('\r\n');
      expect(
        lines.first,
        'Client;Solde;Nombre de factures;Plus ancienne date;Âge (jours)',
      );
      expect(lines[1], '"Awa; Ndiaye";7500;2;01/10/2026;75');
      expect(lines[2], 'Moussa;6000;1;10/12/2026;5');
    });
  });
}
