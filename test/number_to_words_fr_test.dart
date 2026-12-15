// Tests du montant en lettres (français) et de la devise FCFA.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_app/utils/number_to_words_fr.dart';

void main() {
  const table = <int, String>{
    0: 'zéro',
    1: 'un',
    16: 'seize',
    21: 'vingt et un',
    22: 'vingt-deux',
    70: 'soixante-dix',
    71: 'soixante et onze',
    72: 'soixante-douze',
    80: 'quatre-vingts',
    81: 'quatre-vingt-un',
    91: 'quatre-vingt-onze',
    99: 'quatre-vingt-dix-neuf',
    100: 'cent',
    101: 'cent un',
    200: 'deux cents',
    201: 'deux cent un',
    280: 'deux cent quatre-vingts',
    1000: 'mille',
    1001: 'mille un',
    1100: 'mille cent',
    1200: 'mille deux cents',
    2000: 'deux mille',
    7700: 'sept mille sept cents',
    15800: 'quinze mille huit cents',
    80000: 'quatre-vingt mille',
    200000: 'deux cent mille',
    1000000: 'un million',
    2000000: 'deux millions',
    2500000: 'deux millions cinq cent mille',
    1000000000: 'un milliard',
  };

  test('table de référence obligatoire', () {
    for (final entry in table.entries) {
      expect(
        amountInWordsFr(entry.key),
        entry.value,
        reason: 'valeur ${entry.key}',
      );
    }
  });

  test('devise : accords et « de francs CFA »', () {
    expect(amountInWordsFrWithCurrency(0), 'zéro franc CFA');
    expect(amountInWordsFrWithCurrency(1), 'un franc CFA');
    expect(amountInWordsFrWithCurrency(1000), 'mille francs CFA');
    expect(amountInWordsFrWithCurrency(1000000), 'un million de francs CFA');
    expect(
      amountInWordsFrWithCurrency(2000000),
      'deux millions de francs CFA',
    );
    expect(
      amountInWordsFrWithCurrency(2500000),
      'deux millions cinq cent mille francs CFA',
    );
    expect(amountInWordsFrWithCurrency(25000), 'vingt-cinq mille francs CFA');
  });

  test('aucune exception pour 0 à 5 000, ni double espace ni tiret parasite',
      () {
    final allowed = RegExp(r"^[a-zàâçéèêëîïôûùüÿœ]+(-[a-zàâçéèêëîïôûùüÿœ]+)*$");
    for (var value = 0; value <= 5000; value++) {
      final words = amountInWordsFr(value);
      expect(words, isNotEmpty, reason: 'valeur $value');
      expect(words.contains('  '), isFalse, reason: 'valeur $value');
      expect(words.contains('--'), isFalse, reason: 'valeur $value');
      expect(words.contains('- '), isFalse, reason: 'valeur $value');
      expect(words.contains(' -'), isFalse, reason: 'valeur $value');
      // Chaque mot (séparé par des espaces) est une suite de lettres avec
      // tirets internes valides.
      for (final chunk in words.split(' ')) {
        expect(
          allowed.hasMatch(chunk),
          isTrue,
          reason: 'valeur $value : «$chunk» dans «$words»',
        );
      }
    }
  });

  test('100 valeurs aléatoires jusqu’à 999 999 999 999 sans anomalie', () {
    final random = Random(42);
    for (var i = 0; i < 100; i++) {
      final value =
          random.nextInt(1000000) * 1000000 + random.nextInt(1000000);
      final words = amountInWordsFr(value);
      expect(words, isNotEmpty);
      expect(words.contains('  '), isFalse, reason: 'valeur $value');
      expect(words.contains('--'), isFalse, reason: 'valeur $value');
      expect(words.contains('- '), isFalse, reason: 'valeur $value');
      expect(words.contains(' -'), isFalse, reason: 'valeur $value');
      expect(words.contains('cents mille'), isFalse);
      expect(words.contains('quatre-vingts mille'), isFalse);
    }
  });

  test('plafond : au-delà, nombre formaté', () {
    expect(amountInWordsFr(kAmountInWordsMax), contains('cent'));
    expect(amountInWordsFr(kAmountInWordsMax + 1), '1 000 000 000 000');
  });
}
