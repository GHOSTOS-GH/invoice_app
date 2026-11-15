import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keygen/screens/restore_phrase_screen.dart';
import 'package:keygen/services/mnemonic_identity_service.dart';
import 'package:keygen/services/public_key_service.dart';
import 'package:keygen/services/secure_store.dart';

void main() {
  testWidgets('affiche les suggestions BIP-39 à partir de la saisie', (
    tester,
  ) async {
    final service = MnemonicIdentityService(
      secureStore: _MemorySecureStore(),
      random: Random(14),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RestorePhraseScreen(service: service, onRestored: () async {}),
      ),
    );

    await tester.enterText(find.byType(TextField).first, 'ab');
    await tester.pumpAndSettle();

    expect(find.text('abandon'), findsWidgets);
  });

  testWidgets('refuse une phrase dont la somme de contrôle est invalide', (
    tester,
  ) async {
    final service = MnemonicIdentityService(
      secureStore: _MemorySecureStore(),
      random: Random(17),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RestorePhraseScreen(service: service, onRestored: () async {}),
      ),
    );

    for (var index = 0; index < 12; index++) {
      await _enterWord(tester, index, 'abandon');
    }
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Vérifier et restaurer'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Vérifier et restaurer'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Phrase invalide : vérifiez les 12 mots et leur somme de contrôle.',
      ),
      findsOneWidget,
    );
    expect(find.text('Empreinte SHA-256 de la clé publique'), findsNothing);
  });

  testWidgets('restaure les 12 mots et affiche la même empreinte publique', (
    tester,
  ) async {
    final source = MnemonicIdentityService(
      secureStore: _MemorySecureStore(),
      random: Random(42),
    );
    final startup = await source.initialize();
    final expectedFingerprint = (await PublicKeyService().details(
      await source.loadSeed(),
    )).fingerprint;
    final restoredStore = _MemorySecureStore();
    var restored = false;

    await tester.pumpWidget(
      MaterialApp(
        home: RestorePhraseScreen(
          service: MnemonicIdentityService(secureStore: restoredStore),
          onRestored: () async {
            restored = true;
          },
        ),
      ),
    );

    for (var index = 0; index < startup.words.length; index++) {
      await _enterWord(tester, index, startup.words[index]);
    }
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Vérifier et restaurer'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Vérifier et restaurer'));
    await tester.pumpAndSettle();

    expect(find.text(expectedFingerprint), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Continuer'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(restored, isTrue);
  });
}

Future<void> _enterWord(WidgetTester tester, int index, String word) async {
  final field = find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        widget.decoration?.labelText == 'Mot ${index + 1}',
  );
  await tester.scrollUntilVisible(
    field,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.enterText(field, word);
  tester.testTextInput.hide();
  await tester.pump();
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
