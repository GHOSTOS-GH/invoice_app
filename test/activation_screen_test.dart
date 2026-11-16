import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/screens/activation_screen.dart';
import 'package:invoice_app/services/license_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('affiche le code de demande et le contact d’activation',
      (tester) async {
    final requestCode = await RequestCode.fromDeviceId('device-001');
    final snapshot = LicenseSnapshot(
      requestCode: requestCode,
      isLicensed: false,
      isConfigured: false,
      configurationError: 'Activation non configurée.',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ActivationScreen(
          service: LicenseService(
            deviceIdentifierProvider: () async => 'device-001',
            publicKey: '',
          ),
          snapshot: snapshot,
          onActivated: () async {},
        ),
      ),
    );

    expect(find.text(requestCode.formatted), findsOneWidget);
    expect(find.text('WhatsApp · +221 76 842 41 44'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(find.text('mohamed.mbodian047@gmail.com'), findsOneWidget);
    expect(find.text('Activation non configurée.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Activer'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets(
      'clé absente ou de test affiche l’erreur de configuration et interdit l’activation',
      (tester) async {
    for (final publicKey in ['', 'TEST_ONLY_NOT_FOR_SALE']) {
      final service = LicenseService(
        deviceIdentifierProvider: () async => 'device-configuration',
        publicKey: publicKey,
      );
      final snapshot = await service.load();

      await tester.pumpWidget(
        MaterialApp(
          home: ActivationScreen(
            service: service,
            snapshot: snapshot,
            onActivated: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -1000));
      await tester.pumpAndSettle();

      const message =
          "Cette version n'est pas prête à la vente : clé publique manquante";
      expect(find.text(message), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).enabled,
        isFalse,
      );
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Coller'))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Activer'),
            )
            .onPressed,
        isNull,
      );
      expect(
        await service.activate('INVALID'),
        LicenseActivationResult.configurationMissing,
      );
    }
  });
}
