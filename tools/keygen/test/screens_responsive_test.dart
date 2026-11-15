import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:keygen/keygen_app.dart';
import 'package:keygen/screens/activation_generator_screen.dart';
import 'package:keygen/screens/history_screen.dart';
import 'package:keygen/screens/keygen_home_screen.dart';
import 'package:keygen/screens/pin_screens.dart';
import 'package:keygen/screens/public_key_screen.dart';
import 'package:keygen/screens/recovery_phrase_screen.dart';
import 'package:keygen/screens/restore_phrase_screen.dart';
import 'package:keygen/screens/seed_backup_screen.dart';
import 'package:keygen/services/activation_generation_service.dart';
import 'package:keygen/services/history_service.dart';
import 'package:keygen/services/mnemonic_identity_service.dart';
import 'package:keygen/services/pin_lock_service.dart';
import 'package:keygen/services/secure_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Size _phone = Size(320, 760);
const double _textScale = 1.3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
  });

  testWidgets(
    'tous les écrans restent accessibles à 320 dp en clair et sombre',
    (tester) async {
      tester.view.physicalSize = _phone;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final secureStore = _MemorySecureStore();
      final identityService = MnemonicIdentityService(
        secureStore: secureStore,
        random: Random(18),
      );
      final startup = await identityService.initialize();
      final seed = await identityService.loadSeed();
      final pinService = PinLockService(
        secureStore: secureStore,
        random: Random(21),
        hashPin: _fastHash,
      );
      final historyService = HistoryService();
      final generationService = ActivationGenerationService(
        historyService: historyService,
        seedProvider: identityService.loadSeed,
      );
      final keygenScreens = <(String, Widget)>[
        (
          'Génération',
          ActivationGeneratorScreen(
            service: generationService,
            onGenerated: () {},
          ),
        ),
        (
          'Historique',
          HistoryScreen(service: historyService, revision: 0, onChanged: () {}),
        ),
        (
          'Clé publique',
          PublicKeyScreen(seed: seed, onRestore: () {}, onBackup: () {}),
        ),
        (
          'Phrase de récupération',
          RecoveryPhraseScreen(
            service: identityService,
            words: startup.words,
            onConfirmed: () async {},
            onRestore: () {},
          ),
        ),
        (
          'Restaurer une clé',
          RestorePhraseScreen(
            service: identityService,
            onRestored: () async {},
          ),
        ),
        (
          'Créer le PIN',
          PinSetupScreen(
            service: pinService,
            identityService: identityService,
            onConfigured: () async {},
          ),
        ),
        (
          'Déverrouiller',
          PinUnlockScreen(
            service: pinService,
            onVerified: () async {},
            onRestore: () {},
          ),
        ),
        (
          'Sauvegarde chiffrée',
          SeedBackupScreen(
            identityService: identityService,
            onSeedChanged: () async {},
          ),
        ),
        (
          'Accueil et navigation',
          KeygenHomeScreen(
            seed: seed,
            historyService: historyService,
            generationService: generationService,
            identityService: identityService,
            historyRevision: 0,
            isDark: false,
            onLock: () {},
            onHistoryChanged: () {},
            onThemeChanged: (_) {},
            onIdentityRestored: () async {},
          ),
        ),
        (
          'Erreur de démarrage',
          KeygenApp(
            secureStore: _MemorySecureStore()
              ..values[PinLockService.pinHashKey] = 'test-hash',
          ),
        ),
      ];

      for (final (name, screen) in keygenScreens) {
        for (final dark in [false, true]) {
          SharedPreferences.setMockInitialValues({});
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xFF155E75),
                ),
                useMaterial3: true,
              ),
              darkTheme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xFF155E75),
                  brightness: Brightness.dark,
                ),
                useMaterial3: true,
              ),
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: _phone,
                  textScaler: TextScaler.linear(_textScale),
                ),
                child: _screenWithMaterial(screen),
              ),
            ),
          );
          for (var index = 0; index < 8; index++) {
            await tester.pump(const Duration(milliseconds: 80));
          }

          _expectClean(tester, '$name (${dark ? 'sombre' : 'clair'})');
        }
      }
    },
  );
}

Widget _screenWithMaterial(Widget screen) {
  if (screen is ActivationGeneratorScreen ||
      screen is HistoryScreen ||
      screen is PublicKeyScreen) {
    return Scaffold(body: screen);
  }
  return screen;
}

void _expectClean(WidgetTester tester, String screenName) {
  final exception = tester.takeException();
  if (exception is FlutterError) {
    debugPrint(exception.toStringDeep());
  }
  expect(
    exception,
    isNull,
    reason: '$screenName ne doit pas déborder à 320 dp / textScaler 1.3',
  );

  for (final element in find.byType(Text).evaluate()) {
    final text = element.widget as Text;
    final size = text.style?.fontSize;
    if (size == null) continue;
    expect(
      size,
      greaterThanOrEqualTo(12),
      reason: '$screenName : texte « ${text.data} » à $size sp (< 12 sp)',
    );
  }

  final finders = <Finder>[
    find.byType(InkWell),
    find.byType(IconButton),
    find.byType(TextButton),
    find.byType(FilledButton),
    find.byType(OutlinedButton),
    find.byType(ElevatedButton),
    find.byType(ListTile),
    find.byType(Checkbox),
  ];
  for (var index = 0; index < finders.length; index++) {
    final finder = finders[index];
    for (final element in finder.evaluate()) {
      if (index == 0 && _isButtonInternalInkWell(element)) continue;
      final renderObject = element.renderObject;
      if (renderObject is! RenderBox || !renderObject.hasSize) continue;
      expect(
        renderObject.size.height,
        greaterThanOrEqualTo(48),
        reason:
            '$screenName : zone tactile de '
            '${renderObject.size.height.toStringAsFixed(1)} dp',
      );
    }
  }
}

bool _isButtonInternalInkWell(Element element) {
  var found = false;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is ButtonStyleButton || widget is IconButton) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

class _MemorySecureStore implements SecureStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

Future<List<int>> _fastHash({
  required String pin,
  required List<int> salt,
}) async {
  return List<int>.generate(
    32,
    (index) => salt[index % salt.length] ^ pin.codeUnitAt(index % pin.length),
  );
}
