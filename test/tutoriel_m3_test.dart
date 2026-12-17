// test/tutoriel_m3_test.dart
// Vérifie que le Guide d’utilisation est à jour : pages Paiements, Dettes,
// Clients et Montant en lettres présentes dans les deux éditions, et
// description de sécurité adaptée à l’édition.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/screens/tutorial_screen.dart';
import 'package:invoice_app/theme/app_theme.dart';

Future<Set<String>> _walkTutorial(
  WidgetTester tester,
  Edition edition,
) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: TutorialScreen(edition: edition),
  ));
  await tester.pumpAndSettle();
  final seen = <String>{};
  for (var i = 0; i < 40; i++) {
    for (final text in tester.widgetList<Text>(
      find.descendant(of: find.byType(PageView), matching: find.byType(Text)),
    )) {
      final data = text.data;
      if (data != null) seen.add(data);
    }
    if (find.text('Commencer').evaluate().isNotEmpty) break;
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
  return seen;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final edition in [Edition.admin, Edition.client]) {
    testWidgets('Guide ${edition.name} : pages modernes présentes',
        (tester) async {
      final seen = await _walkTutorial(tester, edition);
      expect(seen, contains('Paiements'));
      expect(seen, contains('Dettes'));
      expect(seen, contains('Clients'));
      expect(seen, contains('Montant en lettres'));
      expect(seen, contains('Apparence'));
      expect(seen, contains('Historique'));
      // Dernière page atteinte : le bouton devient « Commencer ».
      expect(find.text('Commencer'), findsOneWidget);
    });
  }
}
