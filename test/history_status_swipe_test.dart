import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/theme/app_theme.dart';

Invoice _invoice(
  String id,
  InvoiceStatus status, {
  int itemCount = 3,
  int day = 1,
}) =>
    Invoice(
      id: id,
      clientName: 'Client $id',
      createdAt: DateTime(2026, 11, day, 9),
      items: List<InvoiceItem>.generate(
        itemCount,
        (index) => InvoiceItem(
          id: '$id-item-$index',
          name: 'Article $index',
          quantity: index + 1,
          unitPrice: 500,
        ),
      ),
      status: status,
      notes: 'Note $id',
      discount: 100,
      taxRate: 5,
    );

Future<void> _pumpHistory(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: HistoryScreen(onInvoiceUpdated: () {}),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('fr_FR', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    InvoiceRepository().resetForTests();
  });

  testWidgets('affiche le nombre de lignes sans débordement à 320 dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => InvoiceRepository()
          .replaceAll([_invoice('trois', InvoiceStatus.enCours)]),
    );

    await _pumpHistory(tester);

    expect(find.text('3 articles'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chaque glissement de statut peut être annulé pendant 5 s',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final cases = <({
      String id,
      InvoiceStatus before,
      InvoiceStatus after,
      bool forward,
    })>[
      (
        id: 'en-cours',
        before: InvoiceStatus.enCours,
        after: InvoiceStatus.enLivraison,
        forward: true,
      ),
      (
        id: 'en-livraison',
        before: InvoiceStatus.enLivraison,
        after: InvoiceStatus.livree,
        forward: true,
      ),
      (
        id: 'livree',
        before: InvoiceStatus.livree,
        after: InvoiceStatus.archivee,
        forward: true,
      ),
      (
        id: 'archivee',
        before: InvoiceStatus.archivee,
        after: InvoiceStatus.livree,
        forward: false,
      ),
      (
        id: 'recul-livree',
        before: InvoiceStatus.livree,
        after: InvoiceStatus.enLivraison,
        forward: false,
      ),
      (
        id: 'recul-livraison',
        before: InvoiceStatus.enLivraison,
        after: InvoiceStatus.enCours,
        forward: false,
      ),
    ];
    final originals = [
      for (var index = 0; index < cases.length; index++)
        _invoice(
          cases[index].id,
          cases[index].before,
          day: index + 1,
        ),
    ];
    final repository = InvoiceRepository();
    await tester.runAsync(() => repository.replaceAll(originals));
    var updateNotifications = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(
          onInvoiceUpdated: () => updateNotifications++,
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    // Les cartes compactes sont plus hautes : on part du bas de la liste,
    // puis on remonte au fil des cas (du plus ancien au plus récent).
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    for (var index = 0; index < cases.length; index++) {
      final testCase = cases[index];
      final card = find.byKey(Key('swipe_${testCase.id}'));
      var guard = 0;
      while (card.evaluate().isEmpty && guard < 8) {
        await tester.drag(find.byType(ListView), const Offset(0, 150));
        await tester.pumpAndSettle();
        guard++;
      }
      await tester.ensureVisible(card);
      // Laisse le défilement se poser avant de calculer le point de glissement.
      await tester.pumpAndSettle();
      await tester.drag(
        card,
        Offset(testCase.forward ? 500 : -500, 0),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        repository.invoices
            .singleWhere((invoice) => invoice.id == testCase.id)
            .status,
        testCase.after,
      );
      expect(updateNotifications, (index * 2) + 1);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('ANNULER'), findsOneWidget);
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar).last);
      expect(snackBar.duration, const Duration(seconds: 5));

      await tester.tap(find.text('ANNULER'));
      await tester.pumpAndSettle();

      final restored = repository.invoices
          .singleWhere((invoice) => invoice.id == testCase.id);
      expect(restored.toJson(), originals[index].toJson());
      expect(updateNotifications, (index + 1) * 2);
    }
  });
}
