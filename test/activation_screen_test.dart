import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  testWidgets('colle une clé formatée automatiquement et l’active', (
    tester,
  ) async {
    final seed = List<int>.generate(32, (index) => index + 10);
    final signer = LicenseSigner(seed);
    final publicKey = await signer.extractPublicKey();
    const deviceId = 'activation-paste-device';
    final requestCode = await RequestCode.fromDeviceId(deviceId);
    final key = await signer.sign(requestCode);
    final pastedKey = ' ${key.value.toLowerCase().replaceAll('-', ' - ')} ';
    final service = LicenseService(
      deviceIdentifierProvider: () async => deviceId,
      publicKey: CrockfordBase32.encode(publicKey.bytes),
    );
    final snapshot = await service.load();
    var activated = false;

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          return {'text': pastedKey};
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ActivationScreen(
          service: service,
          snapshot: snapshot,
          onActivated: () async {
            activated = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Coller'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        key.value);

    await tester.tap(find.text('Activer'));
    await tester.pumpAndSettle();
    expect(activated, isTrue);
    expect((await service.load()).isLicensed, isTrue);
  });
}
