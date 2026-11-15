import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class DemoTicker {
  Duration get elapsed;
  bool get isRunning;
  void start();
  void stop();
  void reset();
}

class StopwatchDemoTicker implements DemoTicker {
  final Stopwatch _stopwatch = Stopwatch();

  @override
  Duration get elapsed => _stopwatch.elapsed;

  @override
  bool get isRunning => _stopwatch.isRunning;

  @override
  void start() => _stopwatch.start();

  @override
  void stop() => _stopwatch.stop();

  @override
  void reset() => _stopwatch.reset();
}

class DemoService extends ChangeNotifier with WidgetsBindingObserver {
  DemoService({
    Duration duration = const Duration(minutes: 15),
    Future<SharedPreferences> Function()? preferencesProvider,
    DemoTicker? ticker,
    DateTime Function()? clock,
  })  : _duration = duration,
        _preferencesProvider =
            preferencesProvider ?? SharedPreferences.getInstance,
        _ticker = ticker ?? StopwatchDemoTicker(),
        _clock = clock ?? DateTime.now;

  static final DemoService instance = DemoService();
  static const String usedSecondsPreference = 'demo_used_seconds';
  static const String firstOpenPreference = 'license_first_open_ms';

  final Duration _duration;
  final Future<SharedPreferences> Function() _preferencesProvider;
  final DemoTicker _ticker;
  final DateTime Function() _clock;

  Duration _used = Duration.zero;
  Timer? _timer;
  bool _initialized = false;
  bool _licensed = false;
  bool _observing = false;
  int _lastPersistedSeconds = 0;
  int _ticksSincePersist = 0;

  bool get isActive => _initialized && !_licensed && remaining > Duration.zero;

  bool get isExpired =>
      _initialized && !_licensed && remaining == Duration.zero;

  Duration get remaining {
    if (!_initialized || _licensed) return Duration.zero;
    final left = _duration - _used - _ticker.elapsed;
    return left > Duration.zero ? left : Duration.zero;
  }

  Future<Duration> initialize({bool isLicensed = false}) async {
    if (_initialized) {
      if (isLicensed) setLicensed(true);
      return remaining;
    }

    final prefs = await _preferencesProvider();
    _licensed = isLicensed;
    final storedSeconds = prefs.getInt(usedSecondsPreference) ?? 0;
    _lastPersistedSeconds = max(0, storedSeconds);
    _used = Duration(seconds: _lastPersistedSeconds);
    if (!prefs.containsKey(firstOpenPreference)) {
      await prefs.setInt(
        firstOpenPreference,
        _clock().millisecondsSinceEpoch,
      );
    }
    _initialized = true;

    if (!_licensed) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
      if (storedSeconds >= _duration.inSeconds) {
        _finish();
      } else {
        _resume();
      }
    }
    return remaining;
  }

  Future<Duration> refreshRemaining() async {
    if (_initialized &&
        !_licensed &&
        _totalUsedSeconds >= _lastPersistedSeconds + 5) {
      await _persistUsage();
    }
    _update();
    return remaining;
  }

  void setLicensed(bool licensed) {
    if (_licensed == licensed) return;
    _licensed = licensed;
    if (licensed) {
      _timer?.cancel();
      _timer = null;
      _ticker.stop();
      if (_initialized) unawaited(_persistUsage(resetTicker: true));
    } else if (_initialized && !isExpired) {
      _resume();
    }
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_initialized || _licensed) return;
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else {
      unawaited(pauseForLifecycle());
    }
  }

  Future<void> pauseForLifecycle() async {
    if (!_initialized || _licensed) return;
    _timer?.cancel();
    _timer = null;
    _ticker.stop();
    await _persistUsage(resetTicker: true);
    notifyListeners();
  }

  void _resume() {
    if (_licensed || !_initialized || isExpired || _ticker.isRunning) return;
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    if (lifecycleState != null && lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _ticker.start();
    _ticksSincePersist = 0;
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _update());
    notifyListeners();
  }

  void _update() {
    if (!_initialized || _licensed) return;
    if (remaining == Duration.zero) {
      _finish();
      return;
    }
    _ticksSincePersist++;
    if (_ticksSincePersist >= 5) {
      _ticksSincePersist = 0;
      unawaited(_persistUsage());
    }
    notifyListeners();
  }

  void _finish() {
    _ticker.stop();
    _timer?.cancel();
    _timer = null;
    unawaited(_persistUsage());
    notifyListeners();
  }

  int get _totalUsedSeconds {
    final milliseconds = (_used + _ticker.elapsed).inMilliseconds;
    final roundedUp = (milliseconds + 999) ~/ 1000;
    return min(_duration.inSeconds, roundedUp);
  }

  Future<void> _persistUsage({bool resetTicker = false}) async {
    final seconds = _totalUsedSeconds;
    if (resetTicker) {
      _ticker.reset();
      _used = Duration(seconds: seconds);
    }
    final prefs = await _preferencesProvider();
    await prefs.setInt(usedSecondsPreference, seconds);
    _lastPersistedSeconds = seconds;
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
