// lib/services/contact_launcher.dart
// Ouverture des contacts (WhatsApp, appel) via url_launcher.

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Normalise un numéro sénégalais pour wa.me / tel:.
///
/// Espaces, tirets, points et parenthèses sont retirés ; « + » et « 00 » sont
/// gérés ; un numéro de 9 chiffres commençant par 7 reçoit le préfixe 221.
/// Retourne null si le numéro est vide ou invalide.
String? normalizeSenegalPhone(String? raw) {
  if (raw == null) return null;
  var digits = raw.replaceAll(RegExp(r'[\s\-\.\(\)]'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('+')) {
    digits = digits.substring(1);
  } else if (digits.startsWith('00')) {
    digits = digits.substring(2);
  }
  if (!RegExp(r'^\d+$').hasMatch(digits)) return null;
  if (digits.length == 9 && digits.startsWith('7')) {
    return '221$digits';
  }
  if (digits.startsWith('221') && digits.length >= 12 && digits.length <= 13) {
    return digits;
  }
  if (digits.length >= 8 && digits.length <= 15) return digits;
  return null;
}

typedef UrlOpener = Future<bool> Function(Uri uri);

class ContactLauncher {
  ContactLauncher({UrlOpener? opener})
      : _opener = opener ??
            ((uri) => launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                ));

  final UrlOpener _opener;

  static Future<bool> _defaultOpen(Uri uri, {String? fallback}) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (fallback != null) {
        try {
          return await launchUrl(Uri.parse(fallback));
        } catch (_) {
          return false;
        }
      }
      return false;
    }
  }

  /// Ouvre WhatsApp sur la conversation du numéro avec [message] prérempli.
  Future<bool> openWhatsApp(String? phone, String message) async {
    final normalized = normalizeSenegalPhone(phone);
    if (normalized == null) return false;
    final uri = Uri.https(
      'wa.me',
      '/$normalized',
      <String, String>{'text': message},
    );
    try {
      final ok = await _opener(uri);
      if (ok) return true;
      return await _defaultOpen(uri);
    } catch (error) {
      debugPrint('ContactLauncher : WhatsApp indisponible ($error)');
      return false;
    }
  }

  /// Ouvre l'application téléphone sur le numéro.
  Future<bool> openCall(String? phone) async {
    final normalized = normalizeSenegalPhone(phone);
    if (normalized == null) return false;
    final uri = Uri(scheme: 'tel', path: '+$normalized');
    try {
      final ok = await _opener(uri);
      if (ok) return true;
      return await _defaultOpen(
        uri,
        fallback: 'tel:$normalized',
      );
    } catch (error) {
      debugPrint('ContactLauncher : appel indisponible ($error)');
      return false;
    }
  }
}
