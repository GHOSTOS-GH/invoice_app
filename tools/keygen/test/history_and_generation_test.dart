import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:keygen/models/sale_record.dart';
import 'package:keygen/services/activation_generation_service.dart';
import 'package:keygen/services/history_service.dart';
import 'package:keygen/services/passphrase_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
  });

  late HistoryService history;
  late ActivationGenerationService generation;
  final seed = List<int>.generate(32, (index) => index + 20);
  var now = DateTime.utc(2026, 2, 1, 12);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    history = HistoryService();
    generation = ActivationGenerationService(
      historyService: history,
      seedProvider: () async => seed,
      clock: () => now,
    );
  });

  test(
    'normalise le code, signe et détecte un doublon sans le recompter',
    () async {
      final first = await generation.generate(
        requestCode: ' abcd-efghjk ',
        clientName: ' Client ',
        paidAmount: 12500,
      );
      now = now.add(const Duration(days: 1));
      final duplicate = await generation.generate(
        requestCode: first.record.requestCode.value.toLowerCase(),
        paidAmount: 99000,
      );

      expect(first.record.requestCode.value, 'ABCDEFGHJK');
      expect(first.record.clientName, 'Client');
      expect(first.alreadyGenerated, isFalse);
      expect(duplicate.alreadyGenerated, isTrue);
      expect(duplicate.record.activationKey, first.record.activationKey);
      expect(duplicate.record.createdAt, first.record.createdAt);
      expect(history.totalCollected(await history.load()), 12500);
    },
  );

  test('refuse un code invalide sans enregistrer une vente', () async {
    await expectLater(
      generation.generate(requestCode: 'INVALIDE'),
      throwsFormatException,
    );
    expect(await history.load(), isEmpty);
  });

  test('calcule le total entier et exporte/import un CSV et JSON', () async {
    await generation.generate(
      requestCode: '0123456789',
      clientName: 'Awa; "Boutique"',
      paidAmount: 10000,
      note: 'Vente\ncomptant',
    );
    await generation.generate(requestCode: '1123456789', paidAmount: 3500);
    final records = await history.load();
    final csv = history.exportCsv(records);
    expect(history.totalCollected(records), 13500);
    expect(csv, startsWith('\uFEFF'));
    expect(csv, contains('"Awa; ""Boutique"""'));
    expect(csv, contains('Vente\ncomptant'));

    SharedPreferences.setMockInitialValues({});
    final importedHistory = HistoryService();
    expect(await importedHistory.importJson(history.exportJson(records)), 2);
    expect(importedHistory.totalCollected(await importedHistory.load()), 13500);
    expect(await importedHistory.importJson(history.exportJson(records)), 2);
    expect(await importedHistory.load(), hasLength(2));
  });

  test('valide la robustesse et refuse les phrases triviales', () {
    expect(PassphrasePolicy.validate('AAAAAAAAAAAA'), isNotNull);
    expect(PassphrasePolicy.validate('JeanDupont1234'), isNotNull);
    expect(PassphrasePolicy.validate('Source-Durable-2026!'), isNull);
    expect(PassphrasePolicy.validate('Court7!'), isNotNull);
  });

  test(
    'importe une vente avec des champs entiers et un montant non décimal',
    () async {
      final sale = await generation.generate(
        requestCode: '9876543210',
        paidAmount: 45000,
      );

      expect(sale.record.paidAmount, isA<int>());
      expect(SaleRecord.fromJson(sale.record.toJson()).paidAmount, 45000);
    },
  );
}
