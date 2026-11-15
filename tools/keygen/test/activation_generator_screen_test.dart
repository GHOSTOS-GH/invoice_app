import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:keygen/screens/activation_generator_screen.dart';
import 'package:keygen/services/activation_generation_service.dart';
import 'package:keygen/services/history_service.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final seed = List<int>.generate(32, (index) => index + 30);

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('génère et affiche une clé de licence vérifiable', (
    tester,
  ) async {
    final service = ActivationGenerationService(
      historyService: HistoryService(),
      seedProvider: () async => seed,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ActivationGeneratorScreen(service: service, onGenerated: () {}),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '01234-56789');
    await tester.enterText(
      find.widgetWithText(TextField, 'Nom du client (facultatif)'),
      'Awa',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Prix payé en FCFA (facultatif)'),
      '15000',
    );
    await tester.tap(find.text('Générer la clé'));
    await tester.pumpAndSettle();

    final requestCode = RequestCode.parse('0123456789');
    final activationKey = await LicenseSigner(seed).sign(requestCode);
    expect(find.text(activationKey.value), findsOneWidget);
    expect(find.text('Clé générée avec succès'), findsOneWidget);

    final publicKey = await LicenseSigner(seed).extractPublicKey();
    expect(
      await LicenseVerifier(publicKey.bytes).verify(requestCode, activationKey),
      isTrue,
    );
  });

  testWidgets('refuse un code invalide et détecte un doublon', (tester) async {
    final service = ActivationGenerationService(
      historyService: HistoryService(),
      seedProvider: () async => seed,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ActivationGeneratorScreen(service: service, onGenerated: () {}),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), 'INVALIDE');
    await tester.tap(find.text('Générer la clé'));
    await tester.pumpAndSettle();
    expect(find.textContaining('10 caractères Crockford'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '0123456789');
    await tester.tap(find.text('Générer la clé'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Générer la clé'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Déjà généré le'), findsOneWidget);
  });
}
