import 'package:flutter_test/flutter_test.dart';

import 'package:invoice_app/config/app_gate.dart';
import 'package:invoice_app/config/edition.dart';

void main() {
  test('admin conserve le parcours connexion puis principal', () {
    expect(
      AppGate.resolve(const AppGateState(edition: Edition.admin)),
      AppGateDestination.login,
    );
    expect(
      AppGate.resolve(const AppGateState(
        edition: Edition.admin,
        isAuthenticatedToday: true,
        demoRemaining: Duration(minutes: 5),
      )),
      AppGateDestination.principal,
    );
  });

  test('client licencié suit assistant, tutoriel et mot de passe optionnel',
      () {
    const base = AppGateState(edition: Edition.client, isLicensed: true);
    expect(AppGate.resolve(base), AppGateDestination.assistant);
    expect(
      AppGate.resolve(base.copyWith(onboardingDone: true)),
      AppGateDestination.tutorial,
    );

    final ready = base.copyWith(onboardingDone: true, tutorialDone: true);
    expect(AppGate.resolve(ready), AppGateDestination.principal);
    expect(
      AppGate.resolve(ready.copyWith(isPasswordEnabled: true)),
      AppGateDestination.login,
    );
    expect(
      AppGate.resolve(ready.copyWith(
        isPasswordEnabled: true,
        isAuthenticatedToday: true,
      )),
      AppGateDestination.principal,
    );
    expect(
      AppGate.resolve(ready.copyWith(isPasswordEnabled: false)),
      AppGateDestination.principal,
    );
  });

  test('démo active ouvre le principal, démo expirée bloque sur licence', () {
    expect(
      AppGate.resolve(const AppGateState(
        edition: Edition.client,
        demoRemaining: Duration(seconds: 1),
      )),
      AppGateDestination.principalDemo,
    );
    expect(
      AppGate.resolve(const AppGateState(edition: Edition.client)),
      AppGateDestination.license,
    );
  });

  test(
      'la résolution respecte les priorités pour toutes les combinaisons client',
      () {
    for (final licensed in [false, true]) {
      for (final demoActive in [false, true]) {
        for (final onboardingDone in [false, true]) {
          for (final tutorialDone in [false, true]) {
            for (final passwordEnabled in [false, true]) {
              for (final authenticated in [false, true]) {
                final state = AppGateState(
                  edition: Edition.client,
                  isLicensed: licensed,
                  demoRemaining:
                      demoActive ? const Duration(seconds: 1) : Duration.zero,
                  onboardingDone: onboardingDone,
                  tutorialDone: tutorialDone,
                  isPasswordEnabled: passwordEnabled,
                  isAuthenticatedToday: authenticated,
                );
                final expected = licensed
                    ? !onboardingDone
                        ? AppGateDestination.assistant
                        : !tutorialDone
                            ? AppGateDestination.tutorial
                            : passwordEnabled && !authenticated
                                ? AppGateDestination.login
                                : AppGateDestination.principal
                    : demoActive
                        ? AppGateDestination.principalDemo
                        : AppGateDestination.license;

                expect(AppGate.resolve(state), expected);
              }
            }
          }
        }
      }
    }
  });
}
