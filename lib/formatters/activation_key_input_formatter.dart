import 'package:flutter/services.dart';
import 'package:license_core/license_core.dart';

class ActivationKeyInputFormatter extends TextInputFormatter {
  const ActivationKeyInputFormatter();

  static final RegExp _separators = RegExp(r'[\s-]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final compact = newValue.text.replaceAll(_separators, '').toUpperCase();
    String normalized;
    try {
      normalized = CrockfordBase32.normalize(compact);
    } on FormatException {
      normalized = compact;
    }

    final formatted = _formatGroups(normalized);
    final selection = newValue.selection;
    if (!selection.isValid) {
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection(
        baseOffset: _formattedOffset(
          newValue.text,
          selection.baseOffset,
          normalized.length,
        ),
        extentOffset: _formattedOffset(
          newValue.text,
          selection.extentOffset,
          normalized.length,
        ),
        affinity: selection.affinity,
        isDirectional: selection.isDirectional,
      ),
    );
  }

  String _formatGroups(String value) {
    final result = StringBuffer();
    for (var index = 0; index < value.length; index++) {
      if (index > 0 && index % 8 == 0) result.write('-');
      result.write(value[index]);
    }
    return result.toString();
  }

  int _formattedOffset(String original, int offset, int totalLength) {
    final safeOffset = offset.clamp(0, original.length);
    final prefixLength =
        original.substring(0, safeOffset).replaceAll(_separators, '').length;
    if (prefixLength == 0) return 0;

    var separatorsBeforeOffset = (prefixLength - 1) ~/ 8;
    if (prefixLength % 8 == 0 && prefixLength < totalLength) {
      separatorsBeforeOffset++;
    }
    return prefixLength + separatorsBeforeOffset;
  }
}
