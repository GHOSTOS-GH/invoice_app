import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/keygen_home_screen.dart';
import 'screens/pin_screens.dart';
import 'screens/recovery_phrase_screen.dart';
import 'screens/restore_phrase_screen.dart';
import 'services/activation_generation_service.dart';
import 'services/history_service.dart';
import 'services/mnemonic_identity_service.dart';
import 'services/pin_lock_service.dart';
import 'services/secure_store.dart';

class KeygenApp extends StatefulWidget {
  const KeygenApp({
    super.key,
    this.secureStore,
    this.historyService,
    this.identityService,
    this.pinLockService,
  });

  final SecureStore? secureStore;
  final HistoryService? historyService;
  final MnemonicIdentityService? identityService;
  final PinLockService? pinLockService;

  @override
  State<KeygenApp> createState() => _KeygenAppState();
}

class _KeygenAppState extends State<KeygenApp> with WidgetsBindingObserver {
  static const String _themePreference = 'keygen_dark_theme_v1';
  final _navigatorKey = GlobalKey<NavigatorState>();

  late final SecureStore _secureStore =
      widget.secureStore ?? const FlutterSecureStore();
  late final MnemonicIdentityService _identityService =
      widget.identityService ??
      MnemonicIdentityService(secureStore: _secureStore);
  late final PinLockService _pinLockService =
      widget.pinLockService ?? PinLockService(secureStore: _secureStore);
  late final HistoryService _historyService =
      widget.historyService ?? HistoryService();

  _AppStage _stage = _AppStage.loading;
  Uint8List? _seed;
  String? _error;
  bool _isDark = false;
  int _historyRevision = 0;
  List<String> _recoveryWords = const [];
  _AppStage? _restoreReturnStage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        _stage == _AppStage.home) {
      _lock();
    }
  }

  Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      _isDark = prefs.getBool(_themePreference) ?? false;
      final startup = await _identityService.initialize();
      if (!mounted) return;
      setState(() {
        _error = null;
        _recoveryWords = startup.words;
        _stage = switch (startup.stage) {
          IdentityStage.recoveryPhrase => _AppStage.recoveryPhrase,
          IdentityStage.setupPin => _AppStage.setupPin,
          IdentityStage.unlock => _AppStage.unlock,
          IdentityStage.restorePhrase => _AppStage.restorePhrase,
        };
      });
    } on IdentityException catch (error) {
      _showStartupError(error.message);
    } on PlatformException catch (error) {
      _showStartupError('Stockage sécurisé indisponible : ${error.message}');
    } on MissingPluginException {
      _showStartupError('Le stockage sécurisé est indisponible.');
    } on PinLockException catch (error) {
      _showStartupError(error.message);
    }
  }

  void _showStartupError(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _stage = _AppStage.error;
    });
  }

  Future<void> _onRecoveryConfirmed() async {
    if (!mounted) return;
    setState(() {
      _error = null;
      _recoveryWords = const [];
      _stage = _AppStage.setupPin;
    });
  }

  Future<void> _onPinConfigured() async {
    await _openHome();
  }

  Future<void> _openHome() async {
    try {
      final seed = await _identityService.loadSeed();
      if (!mounted) return;
      await _historyService.load();
      if (!mounted) return;
      setState(() {
        _seed = seed;
        _error = null;
        _stage = _AppStage.home;
        _historyRevision++;
      });
    } on IdentityException catch (error) {
      _showStartupError(error.message);
    } on HistoryException catch (error) {
      _showStartupError(error.message);
    } on PlatformException catch (error) {
      _showStartupError('Stockage sécurisé indisponible : ${error.message}');
    } on MissingPluginException {
      _showStartupError('Le stockage sécurisé est indisponible.');
    }
  }

  void _lock() {
    if (!mounted || _stage != _AppStage.home) return;
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setState(() {
      _seed = null;
      _stage = _AppStage.unlock;
    });
  }

  Future<void> _onPinVerified() async {
    await _openHome();
  }

  Future<void> _onInitialPhraseRestored() async {
    if (!mounted) return;
    setState(() {
      _error = null;
      _recoveryWords = const [];
      _stage = _AppStage.setupPin;
    });
  }

  Future<void> _onPhraseRestoredFromUnlock() async {
    await _openHome();
  }

  Future<void> _onHomePhraseRestored() async {
    await _openHome();
  }

  Future<void> _setTheme(bool dark) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    await prefs.setBool(_themePreference, dark);
    if (!mounted) return;
    setState(() => _isDark = dark);
  }

  void _onHistoryChanged() {
    if (!mounted) return;
    setState(() => _historyRevision++);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Facturier Keygen',
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: _buildStage(),
    );
  }

  Widget _buildStage() {
    return switch (_stage) {
      _AppStage.loading => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      _AppStage.recoveryPhrase => RecoveryPhraseScreen(
        service: _identityService,
        words: _recoveryWords,
        onConfirmed: _onRecoveryConfirmed,
        onRestore: () => _openRestore(_AppStage.recoveryPhrase),
      ),
      _AppStage.setupPin => PinSetupScreen(
        service: _pinLockService,
        identityService: _identityService,
        onConfigured: _onPinConfigured,
      ),
      _AppStage.unlock => PinUnlockScreen(
        service: _pinLockService,
        onVerified: _onPinVerified,
        onRestore: () => _openRestore(_AppStage.unlock),
      ),
      _AppStage.restorePhrase => RestorePhraseScreen(
        service: _identityService,
        confirmReplace: _restoreReturnStage == _AppStage.unlock,
        onRestored: _restoreReturnStage == _AppStage.unlock
            ? _onPhraseRestoredFromUnlock
            : _onInitialPhraseRestored,
        onCancel: _restoreReturnStage == null
            ? null
            : () => _setStage(_restoreReturnStage!),
      ),
      _AppStage.home => KeygenHomeScreen(
        seed: _seed!,
        historyService: _historyService,
        generationService: ActivationGenerationService(
          historyService: _historyService,
          seedProvider: _identityService.loadSeed,
        ),
        identityService: _identityService,
        historyRevision: _historyRevision,
        isDark: _isDark,
        onLock: _lock,
        onHistoryChanged: _onHistoryChanged,
        onThemeChanged: _setTheme,
        onIdentityRestored: _onHomePhraseRestored,
      ),
      _AppStage.error => Scaffold(
        appBar: AppBar(title: const Text('Facturier Keygen')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? 'Une erreur est survenue.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _initialize,
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
      ),
    };
  }

  void _openRestore(_AppStage returnStage) {
    if (!mounted) return;
    setState(() {
      _restoreReturnStage = returnStage;
      _stage = _AppStage.restorePhrase;
    });
  }

  void _setStage(_AppStage stage) {
    if (!mounted) return;
    setState(() {
      _error = null;
      _stage = stage;
    });
  }

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF155E75),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
    );
  }
}

enum _AppStage {
  loading,
  recoveryPhrase,
  setupPin,
  unlock,
  restorePhrase,
  home,
  error,
}
