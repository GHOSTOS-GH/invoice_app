// test/performance_m3_test.dart
// Recette finale — mesures de performance (debugPrint) :
// ouverture de l'Historique avec 1 000 factures, défilement, ouverture du
// détail, génération PDF de 10 articles. Comparaison avec les mesures P2
// (PDF 10 articles : 1 467 ms après modernisation, 1 320 ms avant).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/pdf/invoice_pdf_builder.dart';
import 'package:invoice_app/services/pdf/pdf_assets.dart';
import 'package:invoice_app/theme/app_theme.dart';

/// Référence PDF 10 articles mesurée en P2 (après modernisation) et P1.
const int _pdfReferenceP2Ms = 1467;
const int _pdfReferenceP1Ms = 1320;

List<Invoice> _manyInvoices(int count) {
  final base = DateTime(2026, 10, 1, 12);
  return List<Invoice>.generate(count, (index) {
    final number = index + 1;
    return Invoice(
      id: '${1700000000000 + index}',
      clientName: 'client $number',
      createdAt: base.subtract(Duration(days: index % 365)),
      status: InvoiceStatus.values[index % InvoiceStatus.values.length],
      items: [
        InvoiceItem(
          id: 'a-$index',
          name: 'Article $number',
          quantity: index % 5 + 1,
          unitPrice: 1000 + index,
        ),
        InvoiceItem(
          id: 'b-$index',
          name: 'Autre $number',
          quantity: 2,
          unitPrice: 500,
        ),
      ],
    );
  });
}

Widget _app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light,
      home: home,
    );

Future<void> _prepareHistory(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  HistoryService.resetCacheForTests();
  tester.view.physicalSize = const Size(430, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    InvoiceRepository().resetForTests();
    await InvoiceRepository().load();
    await InvoiceRepository().replaceAll(_manyInvoices(1000));
  });
}

Invoice _pdfInvoice(int itemCount) => Invoice(
      id: '20261217093000',
      clientName: 'Aïssatou Diop',
      createdAt: DateTime(2026, 12, 17, 9, 30),
      items: List<InvoiceItem>.generate(
        itemCount,
        (index) => InvoiceItem(
          name: 'Article ${index + 1}',
          quantity: 2,
          unitPrice: 1500 + index * 100,
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  testWidgets('Historique 1 000 factures : ouverture, défilement et détail',
      (tester) async {
    await _prepareHistory(tester);

    // --- Ouverture de l'Historique avec 1 000 factures ---
    final openWatch = Stopwatch()..start();
    await tester.pumpWidget(_app(HistoryScreen(onInvoiceUpdated: () {})));
    await tester.pump();
    for (var i = 0; i < 30 && find.text('client 1').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    openWatch.stop();
    expect(find.text('client 1'), findsOneWidget);
    final openMs = openWatch.elapsedMilliseconds;

    // --- Défilement (5 glissements de 600 px) ---
    final scrollWatch = Stopwatch()..start();
    for (var i = 0; i < 5; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 16));
    }
    scrollWatch.stop();
    final scrollMs = scrollWatch.elapsedMilliseconds;

    // --- Ouverture du détail (retour en haut de liste hors mesure) ---
    final listScrollable = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    tester.state<ScrollableState>(listScrollable.first).position.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('client 1'), findsOneWidget);
    final detailWatch = Stopwatch()..start();
    await tester.tap(find.text('client 1'));
    await tester.pump();
    for (var i = 0; i < 30 && find.text('Détails').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    detailWatch.stop();
    expect(find.text('Détails'), findsOneWidget);
    final detailMs = detailWatch.elapsedMilliseconds;

    debugPrint(
      'P3-PERF Historique 1 000 factures — ouverture $openMs ms · '
      'défilement $scrollMs ms · détail $detailMs ms',
    );

    // Garde-fous larges contre une régression grossière (VM de test debug
    // sous charge : la compilation JIT fait varier les durées de plusieurs s).
    expect(openMs, lessThan(15000));
    expect(scrollMs, lessThan(8000));
    expect(detailMs, lessThan(8000));
  });

  test('PDF 10 articles : durée comparée à P2 et P1', () async {
    PdfAssets.resetCache();
    final invoice = _pdfInvoice(10);
    const builder = InvoicePdfBuilder();

    // Premier appel : inclut le chargement des polices (comme en production).
    final watch = Stopwatch()..start();
    final bytes = await builder.build(
      invoice,
      settings: const DocumentSettings(),
      compress: false,
    );
    watch.stop();
    final ms = watch.elapsedMilliseconds;
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));

    final vsP2 = ((ms - _pdfReferenceP2Ms) / _pdfReferenceP2Ms * 100).round();
    final vsP1 = ((ms - _pdfReferenceP1Ms) / _pdfReferenceP1Ms * 100).round();
    final flag = ms > (_pdfReferenceP2Ms * 1.20).round()
        ? 'RÉGRESSION POSSIBLE (> +20 % vs P2)'
        : 'aucune régression significative vs P2';
    debugPrint(
      'P3-PERF PDF 10 articles — $ms ms · ${bytes.length} octets · '
      'vs P2 ($_pdfReferenceP2Ms ms) : ${vsP2 >= 0 ? '+' : ''}$vsP2 % · '
      'vs P1 ($_pdfReferenceP1Ms ms) : ${vsP1 >= 0 ? '+' : ''}$vsP1 % · '
      '$flag',
    );
    expect(ms, lessThan(4000));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
