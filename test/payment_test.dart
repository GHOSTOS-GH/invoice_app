// Tests du modèle de paiement : rétro-compatibilité JSON, états, trop-perçu,
// copie « inchangé » / « rendre non suivie » et réglages.

import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/services/payment_settings_service.dart';

Invoice _invoice({List<Payment>? payments, int price = 10000}) => Invoice(
      id: 'inv-1',
      clientName: 'Mamadou Diallo',
      createdAt: DateTime(2026, 10, 12),
      items: [InvoiceItem(name: 'Article', quantity: 1, unitPrice: price)],
      payments: payments,
    );

void main() {
  group('Modèle Payment', () {
    test('aller-retour JSON et identifiant généré unique', () {
      final payment = Payment(
        amount: 5000,
        date: DateTime(2026, 10, 12, 9, 30),
        method: PaymentMethod.wave,
        note: 'Premier versement',
      );
      final restored = Payment.fromJson(payment.toJson());
      expect(restored.id, payment.id);
      expect(restored.amount, 5000);
      expect(restored.date, payment.date);
      expect(restored.method, PaymentMethod.wave);
      expect(restored.note, 'Premier versement');
      expect(
        Payment(amount: 1, date: DateTime(2026), method: PaymentMethod.especes)
            .id,
        isNot(
          Payment(
            amount: 1,
            date: DateTime(2026),
            method: PaymentMethod.especes,
          ).id,
        ),
      );
    });

    test('moyens de paiement et libellés', () {
      expect(PaymentMethod.values.length, 6);
      expect(PaymentMethod.especes.label, 'Espèces');
      expect(PaymentMethod.wave.label, 'Wave');
      expect(PaymentMethod.orangeMoney.label, 'Orange Money');
      expect(PaymentMethod.freeMoney.label, 'Free Money');
      expect(PaymentMethod.virement.label, 'Virement');
      expect(PaymentMethod.autre.label, 'Autre');
      expect(PaymentMethod.fromName('wave'), PaymentMethod.wave);
      expect(PaymentMethod.fromName('inconnu'), PaymentMethod.autre);
      expect(PaymentMethod.fromName(null), PaymentMethod.autre);
    });
  });

  group('Facture et paiements', () {
    test('ancien JSON sans clé payments = non suivie', () {
      final json = _invoice().toJson()..remove('payments');
      final legacy = Invoice.fromJson(json);
      expect(legacy.payments, isNull);
      expect(legacy.isPaymentTracked, isFalse);
      expect(legacy.paymentStatus, PaymentStatus.untracked);
      expect(legacy.paidTotal, 0);
      // Le solde brut n'est jamais utilisé pour une facture non suivie
      // (aucun badge, aucune dette) : les listes de dettes filtrent
      // isPaymentTracked.
      expect(legacy.payableTotal, 10000);
      expect(legacy.overpaid, 0);
      // Aucune clé payments réécrite pour une facture non suivie.
      expect(legacy.toJson().containsKey('payments'), isFalse);
    });

    test('facture suivie vide : impayée et sérialise payments: []', () {
      final invoice = _invoice(payments: const []);
      final json = invoice.toJson();
      expect(json['payments'], isEmpty);
      final restored = Invoice.fromJson(json);
      expect(restored.isPaymentTracked, isTrue);
      expect(restored.paymentStatus, PaymentStatus.unpaid);
      expect(restored.balance, 10000);
    });

    test('états unpaid, partial, paid, trop-perçu', () {
      final date = DateTime(2026, 10, 12);
      final unpaid = _invoice(payments: const []);
      expect(unpaid.paymentStatus, PaymentStatus.unpaid);

      final partial = _invoice(
        payments: [
          Payment(amount: 4000, date: date, method: PaymentMethod.especes),
        ],
      );
      expect(partial.paymentStatus, PaymentStatus.partial);
      expect(partial.paidTotal, 4000);
      expect(partial.balance, 6000);
      expect(partial.overpaid, 0);

      final paid = _invoice(
        payments: [
          Payment(amount: 4000, date: date, method: PaymentMethod.especes),
          Payment(amount: 6000, date: date, method: PaymentMethod.wave),
        ],
      );
      expect(paid.paymentStatus, PaymentStatus.paid);
      expect(paid.balance, 0);
      expect(paid.overpaid, 0);

      final overpaid = _invoice(
        payments: [
          Payment(amount: 12000, date: date, method: PaymentMethod.especes),
        ],
      );
      expect(overpaid.paymentStatus, PaymentStatus.paid);
      expect(overpaid.balance, 0);
      expect(overpaid.overpaid, 2000);
    });

    test('total à payer nul = payé', () {
      final invoice = Invoice(
        id: 'zero',
        clientName: 'Client',
        createdAt: DateTime(2026, 10, 12),
        items: [InvoiceItem(name: 'Article', quantity: 1, unitPrice: 0)],
        payments: const [],
      );
      expect(invoice.payableTotal, 0);
      expect(invoice.paymentStatus, PaymentStatus.paid);
    });

    test('copyWith : paiements inchangés, remplacés ou rendus non suivis', () {
      final payment = Payment(
        amount: 1000,
        date: DateTime(2026, 10, 12),
        method: PaymentMethod.especes,
      );
      final tracked = _invoice(payments: [payment]);
      final unchanged = tracked.copyWith(notes: 'modifié');
      expect(unchanged.isPaymentTracked, isTrue);
      expect(unchanged.payments!.length, 1);
      final madeUntracked = tracked.copyWith(payments: null);
      expect(madeUntracked.isPaymentTracked, isFalse);
      expect(madeUntracked.payments, isNull);
      // La facture d'origine n'est pas modifiée.
      expect(tracked.isPaymentTracked, isTrue);
      final untracked = _invoice().copyWith(notes: 'x');
      expect(untracked.isPaymentTracked, isFalse);
      final followed = untracked.copyWith(payments: const []);
      expect(followed.isPaymentTracked, isTrue);
    });

    test('lecture tolérante des paiements anciens ou corrompus', () {
      final legacy = _invoice().toJson()
        ..['payments'] = [
          {'amount': 1500.4, 'method': 'inconnu'},
          'pas un objet',
        ];
      final invoice = Invoice.fromJson(legacy);
      expect(invoice.isPaymentTracked, isTrue);
      expect(invoice.payments!.length, 1);
      expect(invoice.payments!.first.amount, 1500);
      expect(invoice.payments!.first.method, PaymentMethod.autre);
    });
  });

  group('PaymentSettings', () {
    test('valeurs par défaut', () {
      final defaults = PaymentSettings.defaults();
      expect(defaults.trackNewInvoices, isTrue);
      expect(defaults.enabledMethods, PaymentMethod.values.toSet());
      expect(defaults.defaultMethod, PaymentMethod.especes);
      expect(defaults.reminderTemplate, PaymentSettings.defaultReminderTemplate);
    });

    test('JSON absent ou partiel = valeurs par défaut', () {
      expect(PaymentSettings.fromJson(null), PaymentSettings.defaults());
      final partial = PaymentSettings.fromJson(const {'trackNewInvoices': false});
      expect(partial.trackNewInvoices, isFalse);
      expect(partial.enabledMethods, PaymentMethod.values.toSet());
      expect(partial.defaultMethod, PaymentMethod.especes);
    });

    test('moyen par défaut désactivé retombe sur un moyen activé', () {
      final settings = PaymentSettings.fromJson(const {
        'enabledMethods': ['wave'],
        'defaultMethod': 'especes',
      });
      expect(settings.enabledMethods, {PaymentMethod.wave});
      expect(settings.defaultMethod, PaymentMethod.wave);
    });

    test('aller-retour JSON', () {
      final settings = PaymentSettings(
        trackNewInvoices: false,
        enabledMethods: {PaymentMethod.wave, PaymentMethod.orangeMoney},
        defaultMethod: PaymentMethod.orangeMoney,
        reminderTemplate: 'Rappel {client}',
      );
      expect(PaymentSettings.fromJson(settings.toJson()), settings);
    });
  });
}
