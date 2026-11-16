import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:keygen/keygen_app.dart';
import 'package:keygen/services/history_service.dart';
import 'package:keygen/services/mnemonic_identity_service.dart';
import 'package:keygen/services/pin_lock_service.dart';
import 'package:keygen/services/secure_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
  });

  testWidgets('premier démarrage, confirmation, PIN et génération complète', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final secureStore = _MemorySecureStore();
    final identityService = MnemonicIdentityService(
      secureStore: secureStore,
      random: Random(18),
    );
    final startup = await identityService.initialize();
    final pinService = PinLockService(
      secureStore: secureStore,
      random: Random(21),
      hashPin: _fastHash,
    );

    await tester.pumpWidget(
      KeygenApp(
        secureStore: secureStore,
        identityService: identityService,
        pinLockService: pinService,
        historyService: HistoryService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(startup.words, hasLength(12));
    expect(find.text('Votre phrase de récupération'), findsOneWidget);
    expect(find.textContaining('Ne les photographiez pas.'), findsOneWidget);
    await tester.tap(find.text('J’ai noté les 12 mots'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    final recoveryFields = tester.widgetList<TextField>(find.byType(TextField));
    for (final field in recoveryFields) {
      final label = field.decoration!.labelText!;
      final position = int.parse(label.substring('Mot '.length));
      await tester.enterText(
        find.byWidgetPredicate(
          (widget) =>
              widget is TextField && widget.decoration?.labelText == label,
        ),
        startup.words[position - 1],
      );
    }
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(3));
    expect(find.text('Confirmer la phrase'), findsOneWidget);
    await tester.ensureVisible(find.text('Confirmer la phrase'));
    await tester.tap(find.text('Confirmer la phrase'));
    await tester.pumpAndSettle();
    expect(find.textContaining('incorrects'), findsNothing);
    expect(find.text('Créer votre PIN'), findsOneWidget);

    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'PIN',
      ),
      '6842',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Confirmer le PIN',
      ),
      '6842',
    );
    await tester.tap(find.text('Enregistrer le PIN'));
    await tester.pumpAndSettle();
    expect(find.text('Générer une clé'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '0123456789');
    await tester.tap(find.text('Générer la clé'));
    await tester.pumpAndSettle();
    expect(find.text('Clé générée avec succès'), findsOneWidget);
    expect(
      secureStore.values,
      isNot(contains(MnemonicIdentityService.pendingPhraseStorageKey)),
    );
    expect(
      secureStore.values,
      contains(MnemonicIdentityService.seedStorageKey),
    );
  });
}

class _MemorySecureStore implements SecureStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

Future<List<int>> _fastHash({
  required String pin,
  required List<int> salt,
}) async {
  return List<int>.generate(
    32,
    (index) => salt[index % salt.length] ^ pin.codeUnitAt(index % pin.length),
  );
}
