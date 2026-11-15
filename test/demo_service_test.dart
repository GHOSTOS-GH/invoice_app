import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/services/demo_service.dart';

class _FakeDemoTicker implements DemoTicker {
  Duration _elapsed = Duration.zero;
  bool _running = false;

  @override
  Duration get elapsed => _elapsed;

  @override
  bool get isRunning => _running;

  void advance(Duration duration) {
    if (_running) _elapsed += duration;
  }

  @override
  void reset() {
    _elapsed = Duration.zero;
  }

  @override
  void start() {
    _running = true;
  }

  @override
  void stop() {
    _running = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('la démo dure 30 minutes d’utilisation et reprend après redémarrage',
      () async {
    final ticker = _FakeDemoTicker();
    final service = DemoService(ticker: ticker);
    addTearDown(service.dispose);

    expect(await service.initialize(), const Duration(minutes: 30));
    ticker.advance(const Duration(minutes: 10));
    expect(await service.refreshRemaining(), const Duration(minutes: 20));

    final restartedTicker = _FakeDemoTicker();
    final restarted = DemoService(ticker: restartedTicker);
    addTearDown(restarted.dispose);
    expect(await restarted.initialize(), const Duration(minutes: 20));
  });

  test('la pause en arrière-plan ne consomme pas la démo', () async {
    final ticker = _FakeDemoTicker();
    final service = DemoService(ticker: ticker);
    addTearDown(service.dispose);
    await service.initialize();

    ticker.advance(const Duration(minutes: 5));
    await service.pauseForLifecycle();
    ticker.advance(const Duration(hours: 1));
    expect(service.remaining, const Duration(minutes: 25));

    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    ticker.advance(const Duration(minutes: 5));
    expect(await service.refreshRemaining(), const Duration(minutes: 20));
  });

  test('la démo expirée ne peut pas être relancée', () async {
    final ticker = _FakeDemoTicker();
    final service = DemoService(ticker: ticker);
    addTearDown(service.dispose);
    await service.initialize();

    ticker.advance(const Duration(minutes: 30));
    expect(await service.refreshRemaining(), Duration.zero);
    expect(service.isExpired, isTrue);

    final restarted = DemoService();
    addTearDown(restarted.dispose);
    expect(await restarted.initialize(), Duration.zero);
  });

  test(
      'la date de première ouverture est informative et la licence ignore la démo',
      () async {
    final service = DemoService(ticker: _FakeDemoTicker());
    addTearDown(service.dispose);
    await service.initialize();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(DemoService.firstOpenPreference), isNotNull);

    service.setLicensed(true);
    expect(service.isActive, isFalse);
    expect(service.remaining, Duration.zero);
  });
}
