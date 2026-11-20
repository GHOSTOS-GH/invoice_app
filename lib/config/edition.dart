import 'package:flutter/foundation.dart' show visibleForTesting;

enum Edition {
  admin,
  client;

  static const String _configuredName = String.fromEnvironment(
    'EDITION',
    defaultValue: 'admin',
  );

  /// Permet aux tests de faire tourner les mêmes widgets dans les deux
  /// éditions sans reconstruire l'application.
  @visibleForTesting
  static Edition? debugOverride;

  static Edition get current =>
      debugOverride ??
      (_configuredName == 'client' ? Edition.client : Edition.admin);

  @visibleForTesting
  static void resetOverride() => debugOverride = null;

  bool get isClient => this == Edition.client;

  String get appName => isClient ? 'Facturier' : 'Gestion de Factures';
}
