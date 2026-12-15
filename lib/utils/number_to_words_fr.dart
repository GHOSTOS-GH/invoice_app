// lib/utils/number_to_words_fr.dart
// Conversion d'un montant entier en lettres (français), règles
// traditionnelles : traits d'union 21–99 sauf « et », accords de vingt, cent,
// million et milliard, « mille » invariable.

const List<String> _units = <String>[
  'zéro',
  'un',
  'deux',
  'trois',
  'quatre',
  'cinq',
  'six',
  'sept',
  'huit',
  'neuf',
  'dix',
  'onze',
  'douze',
  'treize',
  'quatorze',
  'quinze',
  'seize',
  'dix-sept',
  'dix-huit',
  'dix-neuf',
];

const List<String> _tens = <String>[
  '',
  '',
  'vingt',
  'trente',
  'quarante',
  'cinquante',
  'soixante',
];

/// Plafond de la conversion en lettres.
const int kAmountInWordsMax = 999999999999;

/// Nombre de 1 à 99 en lettres.
String _below100(int n, {bool finalPlural = true}) {
  if (n < 20) return _units[n];
  if (n < 70) {
    final ten = n ~/ 10;
    final unit = n % 10;
    if (unit == 0) return _tens[ten];
    if (unit == 1) return '${_tens[ten]} et un';
    return '${_tens[ten]}-${_units[unit]}';
  }
  if (n < 80) {
    // 70-79 : soixante-dix, soixante et onze, soixante-douze...
    if (n == 71) return 'soixante et onze';
    return 'soixante-${_below100(n - 60)}';
  }
  // 80-99 : quatre-vingts (final), quatre-vingt-un (sans « et »).
  if (n == 80) return finalPlural ? 'quatre-vingts' : 'quatre-vingt';
  return 'quatre-vingt-${_below100(n - 80)}';
}

/// Nombre de 1 à 999 en lettres.
String _below1000(int n, {bool finalPlural = true}) {
  if (n < 100) return _below100(n, finalPlural: finalPlural);
  final hundreds = n ~/ 100;
  final rest = n % 100;
  final String prefix;
  if (hundreds == 1) {
    prefix = 'cent';
  } else if (rest == 0 && finalPlural) {
    prefix = '${_units[hundreds]} cents';
  } else {
    prefix = '${_units[hundreds]} cent';
  }
  if (rest == 0) return prefix;
  return '$prefix ${_below100(rest, finalPlural: finalPlural)}';
}

/// Entier positif en lettres. Au-delà de [kAmountInWordsMax], renvoie le
/// nombre formaté avec des espaces.
String amountInWordsFr(int value) {
  if (value < 0) return 'moins ${amountInWordsFr(-value)}';
  if (value > kAmountInWordsMax) return _formatSpaced(value);
  if (value == 0) return 'zéro';

  final parts = <String>[];
  final billions = value ~/ 1000000000;
  final millions = (value ~/ 1000000) % 1000;
  final thousands = (value ~/ 1000) % 1000;
  final units = value % 1000;

  if (billions > 0) {
    parts.add(
      billions == 1
          ? 'un milliard'
          : '${_below1000(billions)} milliards',
    );
  }
  if (millions > 0) {
    parts.add(
      millions == 1
          ? 'un million'
          : '${_below1000(millions)} millions',
    );
  }
  if (thousands > 0) {
    parts.add(
      thousands == 1
          ? 'mille'
          : '${_below1000(thousands, finalPlural: false)} mille',
    );
  }
  if (units > 0) {
    parts.add(_below1000(units));
  }
  return parts.join(' ');
}

/// Montant suivi de la devise FCFA, avec les accords français
/// (« mille francs CFA », « un million de francs CFA »).
String amountInWordsFrWithCurrency(int value) {
  if (value == 0) return 'zéro franc CFA';
  if (value == 1) return 'un franc CFA';
  final words = amountInWordsFr(value);
  if (value > 0 && value % 1000000 == 0) {
    return '$words de francs CFA';
  }
  return '$words francs CFA';
}

String _formatSpaced(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
