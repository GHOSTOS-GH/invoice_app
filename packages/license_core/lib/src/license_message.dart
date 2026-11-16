import 'dart:convert';
import 'dart:typed_data';

import 'request_code.dart';

class LicenseMessage {
  LicenseMessage._();

  static const String defaultProductId = 'facturier-client-v1';

  static Uint8List build(
    RequestCode requestCode, {
    String productId = defaultProductId,
  }) {
    if (productId.trim().isEmpty) {
      throw ArgumentError.value(productId, 'productId', 'ne peut pas être vide');
    }
    return Uint8List.fromList(
      utf8.encode('$productId|${requestCode.value}'),
    );
  }
}
