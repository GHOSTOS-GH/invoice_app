import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:bip39_mnemonic/bip39_mnemonic.dart';

import 'secure_store.dart';

enum IdentityStage { recoveryPhrase, setupPin, unlock, restorePhrase }

class IdentityStartup {
  const IdentityStartup(this.stage, {this.words = const []});

  final IdentityStage stage;
  final List<String> words;
}

class RecoveryChallenge {
  const RecoveryChallenge({required this.positions, required this.words});

  final List<int> positions;
  final List<String> words;

  bool matches(List<String> answers) {
    if (answers.length != words.length) return false;
    for (var index = 0; index < words.length; index++) {
      if (answers[index].trim().toLowerCase() != words[index]) return false;
    }
    return true;
  }
}

class MnemonicIdentityService {
  MnemonicIdentityService({required this.secureStore, Random? random})
    : _random = random ?? Random.secure();

  static const String seedStorageKey = 'keygen_seed_v1';
  static const String pendingPhraseStorageKey = 'keygen_pending_phrase_v1';
  static const String phraseConfirmedStorageKey = 'keygen_phrase_confirmed_v1';

  static const Language language = Language.english;

  final SecureStore secureStore;
  final Random _random;

  Future<IdentityStartup> initialize() async {
    var encodedSeed = await secureStore.read(seedStorageKey);
    var pendingPhrase = await secureStore.read(pendingPhraseStorageKey);
    final pinHash = await secureStore.read('keygen_pin_hash_v1');

    if (encodedSeed == null && pendingPhrase == null) {
      if (pinHash != null) {
        throw const IdentityException(
          'La clé sécurisée est introuvable. Restaurez votre phrase.',
        );
      }
      final mnemonic = Mnemonic.generate(
        language,
        length: MnemonicLength.words12,
      );
      final seed = _seedFromMnemonic(mnemonic);
      encodedSeed = base64Encode(seed);
      pendingPhrase = mnemonic.sentence;
      await secureStore.write(seedStorageKey, encodedSeed);
      await secureStore.write(pendingPhraseStorageKey, pendingPhrase);
      await secureStore.write(phraseConfirmedStorageKey, 'false');
    } else if (encodedSeed == null && pendingPhrase != null) {
      final mnemonic = _parseMnemonic(pendingPhrase);
      encodedSeed = base64Encode(_seedFromMnemonic(mnemonic));
      await secureStore.write(seedStorageKey, encodedSeed);
    }

    if (encodedSeed != null) _decodeSeed(encodedSeed);

    if (pinHash != null) {
      if (pendingPhrase != null) {
        await secureStore.delete(pendingPhraseStorageKey);
        await secureStore.delete(phraseConfirmedStorageKey);
      }
      return const IdentityStartup(IdentityStage.unlock);
    }

    if (await secureStore.read(phraseConfirmedStorageKey) == 'true') {
      return const IdentityStartup(IdentityStage.setupPin);
    }
    if (pendingPhrase != null) {
      return IdentityStartup(
        IdentityStage.recoveryPhrase,
        words: List.unmodifiable(_parseMnemonic(pendingPhrase).words),
      );
    }
    return const IdentityStartup(IdentityStage.restorePhrase);
  }

  Future<RecoveryChallenge> createChallenge() async {
    final phrase = await secureStore.read(pendingPhraseStorageKey);
    if (phrase == null) {
      throw const IdentityException(
        'La phrase temporaire est indisponible. Restaurez votre identité.',
      );
    }
    final words = _parseMnemonic(phrase).words;
    final positions = <int>{};
    while (positions.length < 3) {
      positions.add(_random.nextInt(words.length));
    }
    final orderedPositions = positions.toList()..sort();
    return RecoveryChallenge(
      positions: orderedPositions.map((index) => index + 1).toList(),
      words: orderedPositions.map((index) => words[index]).toList(),
    );
  }

  Future<bool> verifyRecoveryWords(
    RecoveryChallenge challenge,
    List<String> answers,
  ) async {
    if (!challenge.matches(answers)) return false;
    await secureStore.write(phraseConfirmedStorageKey, 'true');
    return true;
  }

  Future<void> finishSetup() async {
    if (await secureStore.read(phraseConfirmedStorageKey) != 'true') {
      throw const IdentityException(
        'Confirmez d’abord les mots de récupération.',
      );
    }
    await secureStore.delete(pendingPhraseStorageKey);
    await secureStore.delete(phraseConfirmedStorageKey);
  }

  Future<Uint8List> loadSeed() async {
    final encoded = await secureStore.read(seedStorageKey);
    if (encoded == null) {
      throw const IdentityException('La clé de signature est introuvable.');
    }
    return _decodeSeed(encoded);
  }

  Future<void> replaceSeed(List<int> seed) async {
    if (seed.length != 32) {
      throw const IdentityException('La graine restaurée est invalide.');
    }
    await secureStore.write(seedStorageKey, base64Encode(seed));
    await secureStore.delete(pendingPhraseStorageKey);
    await secureStore.delete(phraseConfirmedStorageKey);
  }

  Future<void> restoreFromPhrase(String input) async {
    final normalized = input
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .join(' ');
    final mnemonic = _parseMnemonic(normalized);
    final seed = _seedFromMnemonic(mnemonic);
    await secureStore.write(seedStorageKey, base64Encode(seed));
    await secureStore.write(phraseConfirmedStorageKey, 'true');
    await secureStore.delete(pendingPhraseStorageKey);
  }

  static Mnemonic _parseMnemonic(String phrase) {
    try {
      final mnemonic = Mnemonic.fromSentence(phrase, language);
      if (mnemonic.words.length != 12) {
        throw const FormatException();
      }
      return mnemonic;
    } on MnemonicException {
      throw const IdentityException(
        'Phrase invalide : vérifiez les 12 mots et leur somme de contrôle.',
      );
    } on FormatException {
      throw const IdentityException(
        'Phrase invalide : vérifiez les 12 mots et leur somme de contrôle.',
      );
    }
  }

  static Uint8List _seedFromMnemonic(Mnemonic mnemonic) {
    return Uint8List.fromList(mnemonic.seed.take(32).toList());
  }

  static Uint8List _decodeSeed(String value) {
    try {
      final seed = base64Decode(value);
      if (seed.length != 32) throw const FormatException();
      return Uint8List.fromList(seed);
    } on FormatException {
      throw const IdentityException(
        'La clé sécurisée est invalide. Restaurez une phrase valide.',
      );
    }
  }
}

class IdentityException implements Exception {
  const IdentityException(this.message);

  final String message;
}
