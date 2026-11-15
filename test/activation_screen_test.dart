import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:license_core/license_core.dart';

import 'package:invoice_app/screens/activation_screen.dart';
import 'package:invoice_app/services/license_service.dart';

void main() {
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
}
