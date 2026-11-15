class PassphrasePolicy {
  PassphrasePolicy._();

  static String? validate(String value) {
    if (value.length < 12) {
      return 'La phrase de passe doit contenir au moins 12 caractères.';
    }
    final characters = value.runes.toSet();
    if (characters.length < 6 ||
        value.runes.every((character) => character == value.runes.first)) {
      return 'Choisissez une phrase variée, sans répétition excessive.';
    }
    if (_nameAndDigits.hasMatch(value.trim())) {
      return 'Un nom suivi de chiffres est trop facile à deviner.';
    }

    final classes = [
      RegExp(r'[a-z]').hasMatch(value),
      RegExp(r'[A-Z]').hasMatch(value),
      RegExp(r'\d').hasMatch(value),
      RegExp(r'[^A-Za-z0-9]').hasMatch(value),
    ].where((present) => present).length;
    if (classes < 3) {
      return 'Mélangez au moins trois types de caractères.';
    }
    return null;
  }

  static final RegExp _nameAndDigits = RegExp(
    r"^[A-Za-zÀ-ÖØ-öø-ÿ]{2,}(?:[ ._-]+[A-Za-zÀ-ÖØ-öø-ÿ]{2,})?\d{2,}$",
  );
}
