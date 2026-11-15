import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/screens/settings/license_page.dart';
import 'package:invoice_app/services/license_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('fr_FR', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('affiche licence, code, date et avertissement de repli',
      (tester) async {
    final signer = LicenseSigner(List<int>.generate(32, (index) => index + 1));
    final publicKey = await signer.extractPublicKey();
    const deviceId = 'license-page-device';
    final requestCode = await RequestCode.fromDeviceId(deviceId);
    final key = await signer.sign(requestCode);
    final activationDate = DateTime(2026, 12, 4);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(LicenseService.activationKeyPreference, key.value);
    await prefs.setInt(
      LicenseService.activationDatePreference,
      activationDate.millisecondsSinceEpoch,
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr', 'FR'),
        home: ClientLicensePage(
          service: LicenseService(
            deviceIdentityProvider: () async => const DeviceIdentity(
              identifier: deviceId,
              deviceBound: false,
            ),
            publicKey: CrockfordBase32.encode(publicKey.bytes),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Licence activée'), findsOneWidget);
    expect(find.text(requestCode.formatted), findsOneWidget);
    expect(find.text('4 décembre 2026'), findsOneWidget);
    expect(
      find.text(
        'Cet appareil utilise un identifiant de repli. La licence peut ne pas être conservée après la suppression des données de l’application.',
      ),
      findsOneWidget,
    );
  });
}
