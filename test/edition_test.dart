import 'package:flutter_test/flutter_test.dart';

import 'package:invoice_app/config/edition.dart';

void main() {
  test('les éditions exposent leur nom et leur type', () {
    expect(Edition.admin.isClient, isFalse);
    expect(Edition.admin.appName, 'Gestion de Factures');
    expect(Edition.client.isClient, isTrue);
    expect(Edition.client.appName, 'Facturier');
  });

  test('l’édition par défaut est admin', () {
    expect(Edition.current, Edition.admin);
  });
}
