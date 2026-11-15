import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:keygen/models/sale_record.dart';
import 'package:keygen/screens/history_screen.dart';
import 'package:keygen/services/history_service.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('recherche, total, copie et suppression avec confirmation', (
    tester,
  ) async {
    final history = HistoryService();
    final records = await _addSales(history);
    var changed = false;
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText =
              (call.arguments as Map<Object?, Object?>)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryScreen(
            service: history,
            revision: 0,
            onChanged: () => changed = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('${NumberFormat.decimalPattern('fr_FR').format(16000)} FCFA'),
      findsOneWidget,
    );
    expect(find.text('Awa Boutique'), findsOneWidget);
    expect(find.text('Moussa Diop'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Moussa');
    await tester.pumpAndSettle();
    expect(find.text('Moussa Diop'), findsOneWidget);
    expect(find.text('Awa Boutique'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recopier').first);
    await tester.pumpAndSettle();
    expect(copiedText, records.first.activationKey.value);
    expect(find.text('Clé copiée.'), findsOneWidget);

    await tester.tap(find.byTooltip('Supprimer la vente').first);
    await tester.pumpAndSettle();
    expect(find.text('Supprimer cette vente ?'), findsOneWidget);
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();

    expect(await history.load(), hasLength(1));
    expect(changed, isTrue);
  });

  testWidgets('exporte les contenus attendus en CSV et JSON', (tester) async {
    final history = HistoryService();
    final records = await _addSales(history);
    final exports = <({Uint8List bytes, String name, String mimeType})>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryScreen(
            service: history,
            revision: 0,
            onChanged: () {},
            onShareFile: (bytes, name, mimeType) async {
              exports.add((bytes: bytes, name: name, mimeType: mimeType));
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Exporter CSV'));
    await tester.pumpAndSettle();
    expect(exports, hasLength(1));
    expect(exports.last.name, 'historique-facturier.csv');
    expect(exports.last.mimeType, 'text/csv');
    expect(exports.last.bytes.take(3), [0xEF, 0xBB, 0xBF]);
    expect(utf8.decode(exports.last.bytes), contains('Awa Boutique'));

    await tester.tap(find.text('Exporter JSON'));
    await tester.pumpAndSettle();
    expect(exports, hasLength(2));
    expect(exports.last.name, 'historique-facturier.json');
    expect(exports.last.mimeType, 'application/json');
    final exported =
        jsonDecode(utf8.decode(exports.last.bytes)) as Map<String, dynamic>;
    expect(exported['records'], hasLength(records.length));
  });
}

Future<List<SaleRecord>> _addSales(HistoryService history) async {
  final signer = LicenseSigner(List<int>.generate(32, (index) => index + 20));
  final sales = <SaleRecord>[];
  for (final sale in [
    (device: 'history-awa', name: 'Awa Boutique', amount: 12500),
    (device: 'history-moussa', name: 'Moussa Diop', amount: 3500),
  ]) {
    final requestCode = await RequestCode.fromDeviceId(sale.device);
    final activationKey = await signer.sign(requestCode);
    final record = SaleRecord(
      createdAt: DateTime.utc(2026, 2, 1, sale.amount == 12500 ? 1 : 0),
      requestCode: requestCode,
      activationKey: activationKey,
      paidAmount: sale.amount,
      clientName: sale.name,
    );
    await history.saveSale(record);
    sales.add(record);
  }
  return sales;
}
