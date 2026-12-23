// Tests du déverrouillage par empreinte (lot 1) : disponibilité simulée,
// réglage persistant, repli sur le code et deux éditions.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/config/edition.dart';
import 'package:invoice_app/screens/login_screen.dart';
import 'package:invoice_app/screens/settings/security_page.dart';
import 'package:invoice_app/services/auth_service.dart';
import 'package:invoice_app/services/biometric_auth_service.dart';
import 'package:invoice_app/theme/app_theme.dart';
import 'package:invoice_app/utils/constants.dart';

class _FakeBiometricAuthenticator implements BiometricAuthenticator {
  bool available;
  List<BiometricAuthOutcome> outcomes;
  Future<void> Function()? onAuthenticate;
  int availabilityChecks = 0;
  int authenticateCalls = 0;

  _FakeBiometricAuthenticator({
    this.available = true,
    List<BiometricAuthOutcome>? outcomes,
  }) : outcomes = outcomes ?? [BiometricAuthOutcome.success];

  @override
  Future<bool> isAvailable() async {
    availabilityChecks++;
    return available;
  }

  @override
  Future<BiometricAuthOutcome> authenticate() async {
    authenticateCalls++;
    await onAuthenticate?.call();
    if (outcomes.length > 1) return outcomes.removeAt(0);
    return outcomes.isEmpty ? BiometricAuthOutcome.failed : outcomes.first;
  }
}

AuthService _auth({
  Edition edition = Edition.admin,
  required _FakeBiometricAuthenticator fake,
}) =>
    AuthService(
      edition: edition,
      biometrics: BiometricAuthService(authenticator: fake),
    );

Future<void> _pump(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: home));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('BiometricAuthService et AuthService', () {
    test('disponibilité simulée vraie/fausse', () async {
      final fake = _FakeBiometricAuthenticator(available: true);
      expect(await _auth(fake: fake).isBiometricAvailable(), isTrue);
      fake.available = false;
      expect(await _auth(fake: fake).isBiometricAvailable(), isFalse);
    });

    test('réglage faux par défaut, activation refusée si indisponible', () async {
      final fake = _FakeBiometricAuthenticator(available: false);
      final auth = _auth(fake: fake);
      expect(await auth.isBiometricUnlockEnabled(), isFalse);
      expect(await auth.setBiometricUnlockEnabled(true), isFalse);
      expect(await auth.isBiometricUnlockEnabled(), isFalse);
    });

    test('persistance du réglage dans la clé biometric_unlock', () async {
      final fake = _FakeBiometricAuthenticator(available: true);
      final auth = _auth(fake: fake);
      expect(await auth.setBiometricUnlockEnabled(true), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(Constants.biometricUnlockKey), isTrue);

      final reloaded = _auth(fake: fake);
      expect(await reloaded.isBiometricUnlockEnabled(), isTrue);

      expect(await reloaded.setBiometricUnlockEnabled(false), isTrue);
      expect(prefs.getBool(Constants.biometricUnlockKey), isFalse);
      expect(await _auth(fake: fake).isBiometricUnlockEnabled(), isFalse);
    });

    test('succès : débloque la journée comme la saisie du code', () async {
      final fake = _FakeBiometricAuthenticator();
      final auth = _auth(fake: fake);
      await auth.setBiometricUnlockEnabled(true);
      expect(await auth.isAuthenticatedToday(), isFalse);

      expect(
        await auth.unlockWithBiometrics(),
        BiometricAuthOutcome.success,
      );
      expect(fake.authenticateCalls, 1);
      expect(await auth.isAuthenticatedToday(), isTrue);
      // Le code reste valide : le hachage n'est ni remplacé ni modifié.
      expect(await auth.login('Admin', '0000'), isTrue);
    });

    test('échec, annulation, indisponibilité : aucun déblocage', () async {
      for (final outcome in [
        BiometricAuthOutcome.failed,
        BiometricAuthOutcome.cancelled,
        BiometricAuthOutcome.unavailable,
        BiometricAuthOutcome.error,
      ]) {
        SharedPreferences.setMockInitialValues({});
        final fake = _FakeBiometricAuthenticator(outcomes: [outcome]);
        final auth = _auth(fake: fake);
        await auth.setBiometricUnlockEnabled(true);
        expect(await auth.unlockWithBiometrics(), outcome);
        expect(await auth.isAuthenticatedToday(), isFalse);
      }
    });

    test('réglage désactivé ou capteur perdu : aucun appel système', () async {
      final fake = _FakeBiometricAuthenticator();
      final auth = _auth(fake: fake);
      expect(
        await auth.unlockWithBiometrics(),
        BiometricAuthOutcome.disabled,
      );
      expect(fake.authenticateCalls, 0);

      await auth.setBiometricUnlockEnabled(true);
      fake.available = false;
      expect(
        await auth.unlockWithBiometrics(),
        BiometricAuthOutcome.unavailable,
      );
      expect(fake.authenticateCalls, 0);
      expect(await auth.isAuthenticatedToday(), isFalse);
    });

    test('réglage désactivé pendant l’invite système : repli sans session',
        () async {
      final fake = _FakeBiometricAuthenticator();
      final auth = _auth(fake: fake);
      await auth.setBiometricUnlockEnabled(true);
      fake.onAuthenticate = () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(Constants.biometricUnlockKey, false);
      };
      expect(
        await auth.unlockWithBiometrics(),
        BiometricAuthOutcome.disabled,
      );
      expect(await auth.isAuthenticatedToday(), isFalse);
      expect(fake.authenticateCalls, 1);
    });

    test('édition client : la biométrie suit le mot de passe activé',
        () async {
      final fake = _FakeBiometricAuthenticator();
      final auth = _auth(edition: Edition.client, fake: fake);
      // Sans mot de passe client : aucune session à déverrouiller.
      expect(await auth.isPasswordEnabled, isFalse);
      expect(
        await auth.unlockWithBiometrics(),
        BiometricAuthOutcome.disabled,
      );
      expect(fake.authenticateCalls, 0);

      await auth.enablePassword('Boutique', '1234');
      await auth.logout();
      await auth.setBiometricUnlockEnabled(true);
      expect(await auth.isAuthenticatedToday(), isFalse);
      expect(
        await auth.unlockWithBiometrics(),
        BiometricAuthOutcome.success,
      );
      expect(await auth.isAuthenticatedToday(), isTrue);
    });

    test('édition admin : succès et repli code', () async {
      final fake = _FakeBiometricAuthenticator();
      final auth = _auth(fake: fake);
      await auth.logout();
      await auth.setBiometricUnlockEnabled(true);
      expect(
        await auth.unlockWithBiometrics(),
        BiometricAuthOutcome.success,
      );
      expect(await auth.isAuthenticatedToday(), isTrue);
    });
  });

  group('Sécurité : réglage proposé uniquement si disponible', () {
    for (final edition in [Edition.admin, Edition.client]) {
      testWidgets('${edition.name} : masqué si indisponible', (tester) async {
        final fake = _FakeBiometricAuthenticator(available: false);
        final auth = _auth(edition: edition, fake: fake);
        if (edition.isClient) {
          await tester.runAsync(
            () => auth.enablePassword('Boutique', '1234'),
          );
        }
        await _pump(
          tester,
          SecurityPage(edition: edition, authService: auth),
        );
        expect(
          find.text(
            'Déverrouiller par empreinte au lieu du code, une fois par jour',
          ),
          findsNothing,
        );
      });

      testWidgets('${edition.name} : visible, activable et persistant',
          (tester) async {
        final fake = _FakeBiometricAuthenticator(available: true);
        final auth = _auth(edition: edition, fake: fake);
        if (edition.isClient) {
          await tester.runAsync(
            () => auth.enablePassword('Boutique', '1234'),
          );
        }
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: SecurityPage(edition: edition, authService: auth),
          ),
        );
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }

        final label = find.text(
          'Déverrouiller par empreinte au lieu du code, une fois par jour',
        );
        expect(label, findsOneWidget);
        await tester.ensureVisible(label);
        await tester.pump();
        final switchFinder = find.byType(Switch).last;
        expect(tester.widget<Switch>(switchFinder).value, isFalse);
        await tester.tap(switchFinder);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        expect(await auth.isBiometricUnlockEnabled(), isTrue);
        expect(tester.widget<Switch>(find.byType(Switch).last).value, isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('client sans mot de passe : réglage masqué', (tester) async {
      final fake = _FakeBiometricAuthenticator(available: true);
      final auth = _auth(edition: Edition.client, fake: fake);
      await _pump(
        tester,
        SecurityPage(edition: Edition.client, authService: auth),
      );
      expect(
        find.text(
          'Déverrouiller par empreinte au lieu du code, une fois par jour',
        ),
        findsNothing,
      );
    });
  });

  group('Connexion : empreinte proposée puis repli immédiat sur le code', () {
    testWidgets('succès : appel automatique et déverrouillage', (tester) async {
      final fake = _FakeBiometricAuthenticator();
      final auth = _auth(fake: fake);
      await tester.runAsync(() async {
        await auth.setBiometricUnlockEnabled(true);
        await auth.logout();
      });
      var success = 0;
      await _pump(
        tester,
        LoginScreen(
          edition: Edition.admin,
          authService: auth,
          onLoginSuccess: () => success++,
        ),
      );
      expect(fake.authenticateCalls, 1);
      expect(success, 1);
      expect(
        find.text('Déverrouiller par empreinte'),
        findsOneWidget,
      );
      expect(await auth.isAuthenticatedToday(), isTrue);
    });

    testWidgets('échec : le formulaire reste utilisable et le code se connecte',
        (tester) async {
      final fake = _FakeBiometricAuthenticator(
        outcomes: [BiometricAuthOutcome.failed, BiometricAuthOutcome.success],
      );
      final auth = _auth(fake: fake);
      await tester.runAsync(() async {
        await auth.setBiometricUnlockEnabled(true);
        await auth.logout();
      });
      var success = 0;
      await _pump(
        tester,
        LoginScreen(
          edition: Edition.admin,
          authService: auth,
          onLoginSuccess: () => success++,
        ),
      );
      expect(fake.authenticateCalls, 1);
      expect(success, 0);
      expect(find.text('Identifiant'), findsOneWidget);
      expect(find.text('Mot de passe'), findsOneWidget);

      // Le bouton permet de retenter l'empreinte.
      await tester.tap(find.text('Déverrouiller par empreinte'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      expect(success, 1);
    });

    testWidgets('annulation puis connexion par code classique', (tester) async {
      final fake = _FakeBiometricAuthenticator(
        outcomes: [BiometricAuthOutcome.cancelled],
      );
      final auth = _auth(fake: fake);
      await tester.runAsync(() async {
        await auth.setBiometricUnlockEnabled(true);
        await auth.logout();
      });
      var success = 0;
      await _pump(
        tester,
        LoginScreen(
          edition: Edition.admin,
          authService: auth,
          onLoginSuccess: () => success++,
        ),
      );
      expect(success, 0);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Identifiant'),
        'Admin',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mot de passe'),
        '0000',
      );
      await tester.tap(find.text('Se connecter'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      expect(success, 1);
      expect(await auth.isAuthenticatedToday(), isTrue);
    });

    testWidgets('capteur indisponible : aucun bouton et code seul',
        (tester) async {
      final fake = _FakeBiometricAuthenticator(available: false);
      final auth = _auth(fake: fake);
      await tester.runAsync(() async {
        await auth.setBiometricUnlockEnabled(true);
        await auth.logout();
      });
      var success = 0;
      await _pump(
        tester,
        LoginScreen(
          edition: Edition.admin,
          authService: auth,
          onLoginSuccess: () => success++,
        ),
      );
      expect(fake.authenticateCalls, 0);
      expect(find.text('Déverrouiller par empreinte'), findsNothing);
      expect(find.text('Se connecter'), findsOneWidget);
      expect(success, 0);
    });

    testWidgets('client sans mot de passe : pas de proposition biométrique',
        (tester) async {
      final fake = _FakeBiometricAuthenticator();
      final auth = _auth(edition: Edition.client, fake: fake);
      await tester.runAsync(() async {
        await auth.setBiometricUnlockEnabled(true);
      });
      var success = 0;
      await _pump(
        tester,
        LoginScreen(
          edition: Edition.client,
          authService: auth,
          onLoginSuccess: () => success++,
        ),
      );
      expect(fake.authenticateCalls, 0);
      expect(find.text('Déverrouiller par empreinte'), findsNothing);
      expect(success, 0);
    });

    testWidgets('client avec mot de passe : empreinte débloque la journée',
        (tester) async {
      final fake = _FakeBiometricAuthenticator();
      final auth = _auth(edition: Edition.client, fake: fake);
      await tester.runAsync(() async {
        await auth.enablePassword('Boutique', '1234');
        await auth.setBiometricUnlockEnabled(true);
      });
      var success = 0;
      await _pump(
        tester,
        LoginScreen(
          edition: Edition.client,
          authService: auth,
          onLoginSuccess: () => success++,
        ),
      );
      expect(fake.authenticateCalls, 1);
      expect(success, 1);
      expect(await auth.isAuthenticatedToday(), isTrue);
    });
  });
}
