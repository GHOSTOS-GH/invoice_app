// Tests des fiches clients, des numéros sénégalais et du lanceur de contact.

import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_app/models/client.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/contact_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('normalizeSenegalPhone', () {
    test('9 chiffres commençant par 7 : préfixe 221', () {
      expect(normalizeSenegalPhone('771234567'), '221771234567');
    });

    test('+221, 00221 et espaces/tirets', () {
      expect(normalizeSenegalPhone('+221 77 123 45 67'), '221771234567');
      expect(normalizeSenegalPhone('00221-77-123-45-67'), '221771234567');
      expect(normalizeSenegalPhone('77 123 45 67'), '221771234567');
      expect(normalizeSenegalPhone('221771234567'), '221771234567');
    });

    test('numéros invalides', () {
      expect(normalizeSenegalPhone(null), isNull);
      expect(normalizeSenegalPhone(''), isNull);
      expect(normalizeSenegalPhone('abc'), isNull);
      expect(normalizeSenegalPhone('12345'), isNull);
    });
  });

  group('ContactLauncher', () {
    test('WhatsApp construit wa.me avec texte encodé', () async {
      Uri? opened;
      final launcher = ContactLauncher(
        opener: (uri) async {
          opened = uri;
          return true;
        },
      );
      final ok = await launcher.openWhatsApp(
        '77 123 45 67',
        'Bonjour Mamadou, voici votre facture',
      );
      expect(ok, isTrue);
      expect(opened!.host, 'wa.me');
      expect(opened!.path, '/221771234567');
      expect(
        opened!.queryParameters['text'],
        'Bonjour Mamadou, voici votre facture',
      );
    });

    test('appel construit tel:+221...', () async {
      Uri? opened;
      final launcher = ContactLauncher(
        opener: (uri) async {
          opened = uri;
          return true;
        },
      );
      expect(await launcher.openCall('771234567'), isTrue);
      expect(opened!.scheme, 'tel');
      expect(opened!.path, '+221771234567');
    });

    test('numéro invalide : échec sans ouvrir', () async {
      var called = false;
      final launcher = ContactLauncher(
        opener: (uri) async {
          called = true;
          return true;
        },
      );
      expect(await launcher.openWhatsApp('abc', 'x'), isFalse);
      expect(await launcher.openCall(null), isFalse);
      expect(called, isFalse);
    });
  });

  group('ClientService', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      ClientService.instance.resetForTests();
      await ClientService.instance.load();
    });

    test('identité par normalizeKey et sauvegarde des infos', () async {
      final created = await ClientService.instance.saveInfo(
        '  Mamadou   DIALLO ',
        phone: '77 123 45 67',
        address: 'Dakar',
        note: 'Fidèle',
      );
      expect(created, isNotNull);
      expect(created!.name, 'Mamadou   DIALLO');
      expect(ClientService.instance.findByName('mamadou diallo'), isNotNull);
      expect(
        ClientService.instance.findByName('MAMADOU DIALLO')!.phone,
        '77 123 45 67',
      );
    });

    test('aucune fiche si téléphone, adresse et note vides', () async {
      final result =
          await ClientService.instance.saveInfo('Client Sans Fiche', phone: '  ');
      expect(result, isNull);
      expect(ClientService.instance.clients, isEmpty);
    });

    test('la fiche survit à un rechargement et garde son identifiant', () async {
      final created = await ClientService.instance.saveInfo(
        'Awa Ndiaye',
        phone: '770000000',
      );
      await ClientService.instance.saveInfo('awa ndiaye', note: 'VIP');
      final reloaded = ClientService.instance;
      reloaded.resetForTests();
      await reloaded.load();
      final fiche = reloaded.findByName('AWA NDIAYE');
      expect(fiche, isNotNull);
      expect(fiche!.id, created!.id);
      expect(fiche.phone, '770000000');
      expect(fiche.note, 'VIP');
    });

    test('prix spéciaux : ajout, lecture, suppression', () async {
      await ClientService.instance.setSpecialPrice('Awa', 'Riz parfumé', 12000);
      expect(
        ClientService.instance.specialPriceFor('awa', 'riz  PARFUME'),
        12000,
      );
      await ClientService.instance.setSpecialPrice('Awa', 'Riz parfumé', 11000);
      expect(
        ClientService.instance.specialPriceFor('Awa', 'Riz parfumé'),
        11000,
      );
      await ClientService.instance.removeSpecialPrice('Awa', 'Riz parfumé');
      expect(
        ClientService.instance.specialPriceFor('Awa', 'Riz parfumé'),
        isNull,
      );
      // La fiche créée par le prix spécial reste présente.
      expect(ClientService.instance.findByName('Awa'), isNotNull);
    });

    test('JSON ancien ou invalide', () async {
      SharedPreferences.setMockInitialValues({
        'clients': '{"pas": "une liste"}',
      });
      ClientService.instance.resetForTests();
      await ClientService.instance.load();
      expect(ClientService.instance.clients, isEmpty);
    });

    test('supprimer une fiche ne touche pas les clients dérivés', () async {
      await ClientService.instance.saveInfo('Awa', phone: '770000000');
      await ClientService.instance.delete('awa');
      expect(ClientService.instance.findByName('Awa'), isNull);
    });
  });

  group('Client JSON', () {
    test('ancien JSON sans specialPrices et champs optionnels', () {
      final client = Client.fromJson(const {'name': 'Moussa'});
      expect(client.name, 'Moussa');
      expect(client.phone, isNull);
      expect(client.specialPrices, isEmpty);
      expect(client.createdAt, isA<DateTime>());
      final copy = client.copyWith(phone: '771111111');
      expect(copy.id, client.id);
      expect(copy.phone, '771111111');
    });
  });
}
