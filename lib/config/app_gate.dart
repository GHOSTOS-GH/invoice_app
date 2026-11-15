import 'edition.dart';

enum AppGateDestination {
  login,
  principal,
  principalDemo,
  license,
  assistant,
  tutorial,
}

class AppGateState {
  const AppGateState({
    required this.edition,
    this.isLicensed = false,
    this.demoRemaining = Duration.zero,
    this.onboardingDone = false,
    this.tutorialDone = false,
    this.isPasswordEnabled = false,
    this.isAuthenticatedToday = false,
  });

  final Edition edition;
  final bool isLicensed;
  final Duration demoRemaining;
  final bool onboardingDone;
  final bool tutorialDone;
  final bool isPasswordEnabled;
  final bool isAuthenticatedToday;

  AppGateState copyWith({
    bool? isLicensed,
    Duration? demoRemaining,
    bool? onboardingDone,
    bool? tutorialDone,
    bool? isPasswordEnabled,
    bool? isAuthenticatedToday,
  }) =>
      AppGateState(
        edition: edition,
        isLicensed: isLicensed ?? this.isLicensed,
        demoRemaining: demoRemaining ?? this.demoRemaining,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        tutorialDone: tutorialDone ?? this.tutorialDone,
        isPasswordEnabled: isPasswordEnabled ?? this.isPasswordEnabled,
        isAuthenticatedToday: isAuthenticatedToday ?? this.isAuthenticatedToday,
      );
}

class AppGate {
  const AppGate._();

  static AppGateDestination resolve(AppGateState state) {
    if (!state.edition.isClient) {
      return state.isAuthenticatedToday
          ? AppGateDestination.principal
          : AppGateDestination.login;
    }

    if (state.isLicensed) {
      if (!state.onboardingDone) return AppGateDestination.assistant;
      if (!state.tutorialDone) return AppGateDestination.tutorial;
      if (state.isPasswordEnabled && !state.isAuthenticatedToday) {
        return AppGateDestination.login;
      }
      return AppGateDestination.principal;
    }

    if (state.demoRemaining > Duration.zero) {
      return AppGateDestination.principalDemo;
    }
    return AppGateDestination.license;
  }
}
