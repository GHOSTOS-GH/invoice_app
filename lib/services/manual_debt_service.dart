// lib/services/manual_debt_service.dart
// Créances manuelles (clé `manual_debts`) : cache mémoire, notifications
// et persistance. Les montants sont des entiers FCFA.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/manual_debt.dart';
import '../utils/constants.dart';
import '../utils/text_utils.dart';

class ManualDebtService extends ChangeNotifier {
  ManualDebtService._();

  static final ManualDebtService instance = ManualDebtService._();

  final Map<String, ManualDebt> _byId = <String, ManualDebt>{};
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Créances triées de la plus ancienne à la plus récente.
  List<ManualDebt> get debts => _byId.values.toList(growable: false)
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(Constants.manualDebtsKey);
    _byId.clear();
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final entry in decoded) {
            if (entry is! Map) continue;
            final debt = ManualDebt.fromJson(
              entry.map((key, value) => MapEntry('$key', value)),
            );
            if (normalizeKey(debt.clientName).isEmpty || debt.amount <= 0) {
              continue;
            }
            _byId[debt.id] = debt;
          }
        }
      } catch (error) {
        debugPrint('ManualDebtService : JSON illisible ($error)');
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _ensureLoaded() async {
    if (!_loaded) await load();
  }

  ManualDebt? findById(String id) => _byId[id];

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      Constants.manualDebtsKey,
      jsonEncode(
        debts.map((debt) => debt.toJson()).toList(growable: false),
      ),
    );
    notifyListeners();
  }

  /// Crée une créance manuelle. Refuse un nom vide ou un montant <= 0.
  Future<ManualDebt> create({
    required String clientName,
    required int amount,
    String? note,
    String? invoiceId,
    DateTime? createdAt,
  }) async {
    await _ensureLoaded();
    final trimmed = clientName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Le nom du client est obligatoire');
    }
    if (amount <= 0) {
      throw ArgumentError('Le montant doit être un entier supérieur à 0');
    }
    final cleanNote = note?.trim();
    final cleanInvoiceId = invoiceId?.trim();
    final debt = ManualDebt(
      clientName: trimmed,
      amount: amount,
      note: cleanNote == null || cleanNote.isEmpty ? null : cleanNote,
      createdAt: createdAt ?? DateTime.now(),
      invoiceId:
          cleanInvoiceId == null || cleanInvoiceId.isEmpty
              ? null
              : cleanInvoiceId,
    );
    _byId[debt.id] = debt;
    await _persist();
    return debt;
  }

  /// Met à jour une ou plusieurs créances en une seule écriture. Le cache
  /// mémoire est mis à jour immédiatement (comme InvoiceRepository) pour que
  /// les écrans et une annulation restent réactifs.
  Future<void> updateAll(Iterable<ManualDebt> updated) {
    if (!_loaded) {
      return load().then((_) => updateAll(updated));
    }
    var changed = false;
    for (final debt in updated) {
      if (_byId.containsKey(debt.id)) {
        _byId[debt.id] = debt;
        changed = true;
      }
    }
    if (!changed) return Future<void>.value();
    return _persist();
  }

  /// Supprime uniquement la créance ; la facture référencée n'est jamais
  /// touchée.
  Future<void> delete(String id) async {
    await _ensureLoaded();
    if (_byId.remove(id) == null) return;
    await _persist();
  }

  /// Remplace toute la liste (restauration de sauvegarde).
  Future<void> replaceAll(Iterable<ManualDebt> debts) async {
    _byId.clear();
    for (final debt in debts) {
      if (normalizeKey(debt.clientName).isEmpty || debt.amount <= 0) continue;
      _byId[debt.id] = debt;
    }
    _loaded = true;
    await _persist();
  }

  @visibleForTesting
  Future<void> clearForTests() async {
    _byId.clear();
    _loaded = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(Constants.manualDebtsKey);
  }
}
