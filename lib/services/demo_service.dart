import 'package:shared_preferences/shared_preferences.dart';

class DemoService {
  DemoService({
    Duration duration = const Duration(minutes: 30),
    DateTime Function()? clock,
  })  : _duration = duration,
        _clock = clock ?? DateTime.now;

  static final DemoService instance = DemoService();
  static const String _startedAtKey = 'demo_started_at_ms';
  static const String _lastSeenAtKey = 'demo_last_seen_at_ms';
  static const String _expiredKey = 'demo_expired';
  static const Duration _lastSeenWriteInterval = Duration(seconds: 15);

  final Duration _duration;
  final DateTime Function() _clock;

  DateTime? _expiresAt;
  DateTime? _lastSeenAt;
  bool _expired = false;

  bool get isActive => remaining > Duration.zero;

  Duration get remaining {
    if (_expired || _expiresAt == null) return Duration.zero;
    final value = _expiresAt!.difference(_clock());
    return value > Duration.zero ? value : Duration.zero;
  }

  Future<Duration> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final now = _clock();
    if (prefs.getBool(_expiredKey) ?? false) {
      _expired = true;
      return Duration.zero;
    }

    final startedAtMillis = prefs.getInt(_startedAtKey);
    if (startedAtMillis == null) {
      _expiresAt = now.add(_duration);
      _lastSeenAt = now;
      await prefs.setInt(_startedAtKey, now.millisecondsSinceEpoch);
      await prefs.setInt(_lastSeenAtKey, now.millisecondsSinceEpoch);
      return _duration;
    }

    final startedAt = DateTime.fromMillisecondsSinceEpoch(startedAtMillis);
    final lastSeenMillis = prefs.getInt(_lastSeenAtKey);
    final lastSeen = lastSeenMillis == null
        ? startedAt
        : DateTime.fromMillisecondsSinceEpoch(lastSeenMillis);
    if (now.isBefore(startedAt) || now.isBefore(lastSeen)) {
      await _markExpired(prefs);
      return Duration.zero;
    }

    _expiresAt = startedAt.add(_duration);
    _lastSeenAt = lastSeen;
    return _persistCurrentTime(prefs, now);
  }

  Future<Duration> refreshRemaining() async {
    final prefs = await SharedPreferences.getInstance();
    final now = _clock();
    if (_expired || _expiresAt == null) return Duration.zero;

    if (_lastSeenAt != null && now.isBefore(_lastSeenAt!)) {
      await _markExpired(prefs);
      return Duration.zero;
    }
    return _persistCurrentTime(prefs, now);
  }

  Future<Duration> _persistCurrentTime(
    SharedPreferences prefs,
    DateTime now,
  ) async {
    final value = remaining;
    if (value == Duration.zero) {
      await _markExpired(prefs);
      return Duration.zero;
    }

    if (_lastSeenAt == null ||
        now.difference(_lastSeenAt!) >= _lastSeenWriteInterval) {
      await prefs.setInt(_lastSeenAtKey, now.millisecondsSinceEpoch);
      _lastSeenAt = now;
    }
    return value;
  }

  Future<void> _markExpired(SharedPreferences prefs) async {
    _expired = true;
    _expiresAt = null;
    await prefs.setBool(_expiredKey, true);
  }
}
