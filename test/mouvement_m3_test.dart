// test/mouvement_m3_test.dart
// Recette finale — mouvement : tout est désactivé par disableAnimations,
// aucune animation ne dépasse 600 ms, et aucun Timer/controller ne fuit à
// l'ouverture/fermeture répétée des écrans principaux.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/main.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/screens/history_screen.dart';
import 'package:invoice_app/screens/home_screen.dart';
import 'package:invoice_app/screens/new_invoice_screen.dart';
import 'package:invoice_app/screens/settings/document_page.dart';
import 'package:invoice_app/services/client_service.dart';
import 'package:invoice_app/services/document_settings_service.dart';
import 'package:invoice_app/services/history_service.dart';
import 'package:invoice_app/services/invoice_image_service.dart';
import 'package:invoice_app/services/invoice_repository.dart';
import 'package:invoice_app/services/payment_settings_service.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/utils/formatters.dart';
import 'package:invoice_app/widgets/motion/motion.dart';

Invoice _invoice(String id, {String client = 'Client Test'}) => Invoice(
      id: id,
      clientName: client,
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      items: [InvoiceItem(name: 'Article', quantity: 1, unitPrice: 3000)],
      payments: const [],
    );

class _StubRenderer implements InvoiceImageRenderer {
  static final Uint8List _png = Uint8List.fromList(
    img.encodePng(img.Image(width: 20, height: 28)),
  );

  @override
  Future<InvoiceImageResult> render(
    Invoice invoice, {
    DocumentSettings? settings,
    DocumentImageFormat? imageFormat,
    InvoiceOutputFormat output = InvoiceOutputFormat.png,
    int? jpgQuality,
  }) async =>
      InvoiceImageResult(
        pages: [_png],
        format: imageFormat ?? DocumentImageFormat.a4,
        forcedA4: false,
      );
}

Widget _app(Widget home, {bool disableAnimations = false}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: disableAnimations
          ? MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: home,
            )
          : home,
    );

Future<void> _pumpFrames(WidgetTester tester,
    {int count = 10, int ms = 50}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

Future<void> _seed(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  HistoryService.resetCacheForTests();
  ClientService.instance.resetForTests();
  PaymentSettingsService.instance.resetForTests();
  await tester.runAsync(() async {
    InvoiceRepository().resetForTests();
    await InvoiceRepository().load();
    await InvoiceRepository().replaceAll([
      _invoice('inv-111111', client: 'Awa Ndiaye'),
      _invoice('inv-222222', client: 'Moussa Diallo'),
    ]);
    await ClientService.instance.load();
    await PaymentSettingsService.instance.loadSettings();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));

  setUp(() {
    DocumentSettingsService.settingsNotifier.value = DocumentSettings.defaults();
  });

  group('Durées et désactivation du mouvement', () {
    test('aucune animation du kit ne dépasse 600 ms', () {
      expect(kMotionAmount.inMilliseconds, lessThanOrEqualTo(600));
      expect(kMotionSuccess.inMilliseconds, lessThanOrEqualTo(600));
      expect(kMotionShimmer.inMilliseconds, lessThanOrEqualTo(600));
      // Cascade maximale : 8 × 40 ms de délai + 280 ms d'animation = 600 ms.
      expect(
        kMotionCascadeStepMs * kMotionCascadeCap + 280,
        lessThanOrEqualTo(600),
      );
    });

    testWidgets('FadeSlideIn en cascade (index 8) devient visible en 600 ms',
        (tester) async {
      await tester.pumpWidget(_app(
        const Scaffold(body: FadeSlideIn(index: 8, child: Text('Cascade'))),
      ));
      await tester.pump();
      final start = tester.widget<Opacity>(find.byType(Opacity));
      expect(start.opacity, 0);
      await tester.pump(const Duration(milliseconds: 599));
      final almost = tester.widget<Opacity>(find.byType(Opacity));
      expect(almost.opacity, greaterThan(0.95));
      await tester.pump(const Duration(milliseconds: 1));
      final done = tester.widget<Opacity>(find.byType(Opacity));
      expect(done.opacity, 1);
    });

    testWidgets('SuccessCheck se termine en 600 ms et appelle onCompleted',
        (tester) async {
      var completed = 0;
      await tester.pumpWidget(_app(
        Scaffold(body: SuccessCheck(onCompleted: () => completed++)),
      ));
      await tester.pump();
      for (var i = 0; i < 37; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      // 592 ms écoulées : la coche n'est pas encore terminée.
      expect(completed, 0);
      await tester.pump(const Duration(milliseconds: 16));
      expect(completed, 1);
    });

    testWidgets('AnimatedAmount atteint le montant final en 600 ms',
        (tester) async {
      await tester.pumpWidget(_app(
        const Scaffold(body: Center(child: AnimatedAmount(amount: 125000))),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text(formatCurrency(125000), skipOffstage: false),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(formatCurrency(125000)), findsOneWidget);
    });

    testWidgets('disableAnimations : tout est instantané et sans frame animée',
        (tester) async {
      var completed = 0;
      await tester.pumpWidget(_app(
        Scaffold(
          body: Column(
            children: [
              const FadeSlideIn(index: 8, child: Text('Cascade')),
              const AnimatedAmount(amount: 7500),
              SuccessCheck(onCompleted: () => completed++),
              const ShimmerBox(height: 20),
            ],
          ),
        ),
        disableAnimations: true,
      ));
      await tester.pump();
      await tester.pump();
      expect(find.byType(Opacity), findsNothing);
      expect(find.text(formatCurrency(7500)), findsOneWidget);
      expect(completed, 1);
      expect(tester.binding.transientCallbackCount, 0);
      await _pumpFrames(tester, count: 5, ms: 100);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('disableAnimations : Accueil et Historique sans frame animée',
        (tester) async {
      tester.view.physicalSize = const Size(500, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _seed(tester);

      await tester.pumpWidget(_app(
        HomeScreen(
          onNewInvoice: () {},
          onOpenSettings: () {},
          onOpenHistory: (_) {},
        ),
        disableAnimations: true,
      ));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await _pumpFrames(tester, count: 8);
      expect(find.text('Awa Ndiaye'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('disableAnimations : Historique sans frame animée',
        (tester) async {
      tester.view.physicalSize = const Size(500, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _seed(tester);

      await tester.pumpWidget(_app(
        HistoryScreen(onInvoiceUpdated: () {}),
        disableAnimations: true,
      ));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await _pumpFrames(tester, count: 8);
      expect(find.text('Awa Ndiaye'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('Ouverture / fermeture répétées : aucun Timer ni controller orphelin',
      () {
    testWidgets('écrans principaux et navigation, 3 cycles complets',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _seed(tester);

      for (var cycle = 0; cycle < 3; cycle++) {
        await tester.pumpWidget(_app(const MainScreen(edition: Edition.admin)));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await _pumpFrames(tester, count: 10);

        // Ouvre la création plein écran puis la ferme.
        await tester.tap(find.byTooltip('Nouvelle facture').last);
        await tester.pumpAndSettle();
        expect(find.text('Nouvelle Facture'), findsOneWidget);
        await tester.tap(find.byTooltip('Fermer').first);
        await tester.pumpAndSettle();
        expect(find.text('Nouvelle Facture'), findsNothing);

        // Stats et Réglages.
        await tester.tap(find.text('Stats').last);
        await _pumpFrames(tester, count: 8);
        await tester.tap(find.text('Réglages').last);
        await _pumpFrames(tester, count: 8);

        // Historique : laisse un anti-rebond de recherche en attente puis
        // démonte l'écran (le minuteur doit être annulé au dispose).
        await tester.tap(find.text('Historique').last);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await _pumpFrames(tester, count: 8);
        final search = find.byType(TextField).first;
        await tester.enterText(search, 'Awa');
        await tester.pump(const Duration(milliseconds: 50));

        // Démonte tout : minuteurs et controllers doivent être libérés.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      await _pumpFrames(tester, count: 4);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('Historique : minuteur de mise en évidence annulé au dispose',
        (tester) async {
      await _seed(tester);
      final highlight = ValueNotifier<String?>('inv-111111');
      await tester.pumpWidget(_app(HistoryScreen(
        onInvoiceUpdated: () {},
        highlightNotifier: highlight,
      )));
      await _pumpFrames(tester, count: 8);
      // Le minuteur de 3 s est actif ; on démonte avant son échéance.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      highlight.dispose();
      expect(tester.takeException(), isNull);
    });

    testWidgets('création : feuille article et brouillon libérés au dispose',
        (tester) async {
      await _seed(tester);
      await tester.pumpWidget(_app(NewInvoiceScreen(onInvoiceCreated: () {})));
      await _pumpFrames(tester, count: 8);
      await tester.tap(find.byTooltip('Ajouter un article').first);
      await _pumpFrames(tester, count: 6);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('kit de mouvement démonté en pleine animation', (tester) async {
      await tester.pumpWidget(_app(
        const Scaffold(
          body: Column(
            children: [
              FadeSlideIn(index: 8, child: Text('Cascade')),
              AnimatedAmount(amount: 125000),
              SuccessCheck(),
              ShimmerBox(height: 20),
            ],
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('page Facture : anti-rebond d’aperçu annulé au dispose',
        (tester) async {
      tester.view.physicalSize = const Size(500, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(
        DocumentSettingsPage(imageService: _StubRenderer()),
      ));
      await _pumpFrames(tester, count: 8);
      // Modifie un champ pour armer le minuteur de 400 ms.
      final fields = find.byType(TextField);
      if (fields.evaluate().isNotEmpty) {
        await tester.enterText(fields.first, 'Boutique modifiée');
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
