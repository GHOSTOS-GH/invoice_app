// lib/services/client_service.dart
// Fiches clients (clé `clients`) : cache mémoire, notifications et
// persistance. L'identité d'un client est son nom normalisé.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/client.dart';
import '../utils/constants.dart';
import '../utils/text_utils.dart';

class ClientService extends ChangeNotifier {
  ClientService._();

  static final ClientService instance = ClientService._();

  final Map<String, Client> _byKey = <String, Client>{};
  bool _loaded = false;

  bool get isLoaded => _loaded;

  List<Client> get clients =>
      _byKey.values.toList(growable: false)
        ..sort((a, b) => normalizeKey(a.name).compareTo(normalizeKey(b.name)));

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(Constants.clientsKey);
    _byKey.clear();
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final entry in decoded) {
            if (entry is! Map) continue;
            final client = Client.fromJson(
              entry.map((key, value) => MapEntry('$key', value)),
            );
            final key = normalizeKey(client.name);
            if (key.isEmpty) continue;
            _byKey[key] = client;
          }
        }
      } catch (error) {
        debugPrint('ClientService : JSON illisible ($error)');
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _ensureLoaded() async {
    if (!_loaded) await load();
  }

  Client? findByName(String name) => _byKey[normalizeKey(name)];

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      Constants.clientsKey,
      jsonEncode(_byKey.values.map((c) => c.toJson()).toList()),
    );
    notifyListeners();
  }

  /// Enregistre une fiche complète (remplace celle du même nom).
  Future<Client> upsert(Client client) async {
    await _ensureLoaded();
    final key = normalizeKey(client.name);
    if (key.isEmpty) return client;
    final existing = _byKey[key];
    final stored = Client(
      id: existing?.id ?? client.id,
      name: client.name.trim(),
      phone: client.phone,
      address: client.address,
      note: client.note,
      createdAt: existing?.createdAt ?? client.createdAt,
      specialPrices: client.specialPrices,
    );
    _byKey[key] = stored;
    await _persist();
    return stored;
  }

  /// Met à jour téléphone, adresse et note. Crée la fiche dès qu'au moins une
  /// valeur est renseignée ; ne fait rien si tout est vide et sans fiche.
  Future<Client?> saveInfo(
    String name, {
    String? phone,
    String? address,
    String? note,
  }) async {
    await _ensureLoaded();
    final trimmed = name.trim();
    final key = normalizeKey(trimmed);
    if (key.isEmpty || key == normalizeKey('Client inconnu')) return null;

    String? clean(String? value) {
      final v = value?.trim();
      return (v == null || v.isEmpty) ? null : v;
    }

    final existing = _byKey[key];
    // Un champ omis (null) conserve la valeur existante ; une chaîne vide
    // l'efface explicitement.
    final cleanPhone = phone == null ? existing?.phone : clean(phone);
    final cleanAddress = address == null ? existing?.address : clean(address);
    final cleanNote = note == null ? existing?.note : clean(note);

    if (cleanPhone == null &&
        cleanAddress == null &&
        cleanNote == null &&
        existing == null) {
      return null;
    }
    final client = (existing ??
            Client(
              name: trimmed,
              specialPrices: const <String, int>{},
            ))
        .copyWith(
          phone: cleanPhone,
          address: cleanAddress,
          note: cleanNote,
        );
    _byKey[key] = client;
    await _persist();
    return client;
  }

  /// Supprime uniquement la fiche : les factures ne sont jamais touchées.
  Future<void> delete(String name) async {
    await _ensureLoaded();
    final key = normalizeKey(name);
    if (_byKey.remove(key) != null) await _persist();
  }

  /// Définit un prix spécial pour [productName] (clé normalisée).
  Future<Client?> setSpecialPrice(
    String name,
    String productName,
    int price,
  ) async {
    await _ensureLoaded();
    if (price <= 0) return null;
    final productKey = normalizeKey(productName);
    final client = findByName(name);
    final Map<String, int> prices = <String, int>{
      ...?client?.specialPrices,
    };
    prices[productKey] = price;
    final saved = await saveInfo(
      name,
      phone: client?.phone,
      address: client?.address,
      note: client?.note,
    );
    final base = saved ?? findByName(name) ?? Client(name: name.trim());
    final updated = base.copyWith(specialPrices: prices);
    _byKey[normalizeKey(name)] = updated;
    await _persist();
    return updated;
  }

  Future<Client?> removeSpecialPrice(String name, String productName) async {
    await _ensureLoaded();
    final client = findByName(name);
    if (client == null) return null;
    final prices = <String, int>{...client.specialPrices}
      ..remove(normalizeKey(productName));
    final updated = client.copyWith(specialPrices: prices);
    _byKey[normalizeKey(name)] = updated;
    await _persist();
    return updated;
  }

  int? specialPriceFor(String name, String productName) {
    final client = findByName(name);
    if (client == null) return null;
    return client.specialPrices[normalizeKey(productName)];
  }

  Future<void> replaceAll(List<Client> clients) async {
    _byKey.clear();
    for (final client in clients) {
      final key = normalizeKey(client.name);
      if (key.isNotEmpty) _byKey[key] = client;
    }
    _loaded = true;
    await _persist();
  }

  @visibleForTesting
  void resetForTests() {
    _byKey.clear();
    _loaded = false;
  }
}
