import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:invoice_app/formatters/activation_key_input_formatter.dart';

void main() {
  const formatter = ActivationKeyInputFormatter();

  test('met en majuscules et insère un tiret après chaque groupe de 8', () {
    final result = formatter.formatEditUpdate(
      const TextEditingValue(),
      const TextEditingValue(
        text: 'abcd1234efgh5678qrst',
        selection: TextSelection.collapsed(offset: 20),
      ),
    );

    expect(result.text, 'ABCD1234-EFGH5678-QRST');
    expect(result.selection.baseOffset, result.text.length);
  });

  test('normalise des espaces et tirets collés en groupes canoniques', () {
    final result = formatter.formatEditUpdate(
      const TextEditingValue(),
      const TextEditingValue(
        text: ' abcd1234 - efgh 5678qrst ',
        selection: TextSelection.collapsed(offset: 26),
      ),
    );

    expect(result.text, 'ABCD1234-EFGH5678-QRST');
  });

  test('place le curseur après le séparateur inséré au huitième caractère', () {
    final result = formatter.formatEditUpdate(
      const TextEditingValue(),
      const TextEditingValue(
        text: 'ABCDEFGHX',
        selection: TextSelection.collapsed(offset: 8),
      ),
    );

    expect(result.text, 'ABCDEFGH-X');
    expect(result.selection.baseOffset, 9);
  });
}
