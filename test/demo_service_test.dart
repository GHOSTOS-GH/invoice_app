import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/services/demo_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('la démo dure 30 minutes et reste la même après redémarrage',
      () async {
    var now = DateTime(2026, 11, 15, 10);
    final service = DemoService(clock: () => now);

    expect(await service.initialize(), const Duration(minutes: 30));
    now = now.add(const Duration(minutes: 10));
    expect(await service.refreshRemaining(), const Duration(minutes: 20));

    final restarted = DemoService(clock: () => now);
    expect(await restarted.initialize(), const Duration(minutes: 20));
  });

  test('la démo expirée ne peut pas être relancée', () async {
    var now = DateTime(2026, 11, 15, 10);
    final service = DemoService(clock: () => now);
    await service.initialize();

    now = now.add(const Duration(minutes: 30));
    expect(await service.refreshRemaining(), Duration.zero);
    expect(await DemoService(clock: () => now).initialize(), Duration.zero);
  });

  test('un recul de l’horloge expire la démo au lieu de la prolonger',
      () async {
    var now = DateTime(2026, 11, 15, 10);
    final service = DemoService(clock: () => now);
    await service.initialize();

    now = now.subtract(const Duration(seconds: 1));
    expect(await DemoService(clock: () => now).initialize(), Duration.zero);
  });
}
