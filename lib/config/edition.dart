enum Edition {
  admin,
  client;

  static const String _configuredName = String.fromEnvironment(
    'EDITION',
    defaultValue: 'admin',
  );

  static Edition get current =>
      _configuredName == 'client' ? Edition.client : Edition.admin;

  bool get isClient => this == Edition.client;

  String get appName => isClient ? 'Facturier' : 'Gestion de Factures';
}
