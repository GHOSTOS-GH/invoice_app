// lib/services/storage_service.dart
// Gestion du stockage des factures et des brouillons

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/invoice.dart';
import '../utils/constants.dart';
import '../utils/text_utils.dart';
import 'client_price_index.dart';

class StorageService {
  // ---------- Factures ----------
  Future<void> saveInvoices(List<Invoice> invoices) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = invoices.map((invoice) => invoice.toJson()).toList();
    final jsonString = jsonEncode(jsonList);
    await prefs.setString(Constants.invoicesKey, jsonString);
  }

  Future<List<Invoice>> loadInvoices() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(Constants.invoicesKey);
    if (jsonString == null) return [];
    try {
      final jsonList = jsonDecode(jsonString) as List;
      return jsonList
          .map((json) => Invoice.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      // Relance l'exception pour que l'appelant puisse afficher un message utilisateur
      debugPrint('Erreur lors du chargement des factures: $e');
      rethrow;
    }
  }

  Future<void> addInvoice(Invoice invoice) async {
    final invoices = await loadInvoices();
    invoices.add(invoice);
    await saveInvoices(invoices);
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(Constants.invoicesKey);
  }

  // ---------- Brouillon de facture ----------
  /// [extra] ajoute des clés propres au brouillon (choix de paiement) sans
  /// toucher au modèle de facture : les anciens JSON restent lisibles.
  Future<void> saveDraft(Invoice draft, {Map<String, dynamic>? extra}) async {
    final prefs = await SharedPreferences.getInstance();
    final json = draft.toJson();
    if (extra != null) json.addAll(extra);
    final jsonString = jsonEncode(json);
    await prefs.setString(Constants.draftInvoiceKey, jsonString);
  }

  /// Clés complémentaires du brouillon (null si absent ou illisible).
  Future<Map<String, dynamic>?> loadDraftExtra() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(Constants.draftInvoiceKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<Invoice?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(Constants.draftInvoiceKey);
    if (jsonString == null) return null;
    try {
      final jsonMap = jsonDecode(jsonString) as Map<String, dynamic>;
      return Invoice.fromJson(jsonMap);
    } catch (e) {
      debugPrint('Erreur lors du chargement du brouillon: $e');
      return null;
    }
  }

  Future<void> clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(Constants.draftInvoiceKey);
  }

  // ---------- Prix historiques (dernier prix par client / produit) ----------

  /// Retourne le dernier prix unitaire du [productName] vendu à [clientName].
  /// Délègue à [ClientPriceIndex] (compatibilité de l'ancienne API).
  Future<int?> getLastPriceForClientProduct(
      String clientName, String productName) async {
    final map = await getClientPriceMap(clientName);
    return map[normalizeKey(productName)];
  }

  /// Retourne la map { clé produit normalisée -> dernierPrixUnitaire } pour
  /// le client. Délègue à [ClientPriceIndex] (compatibilité).
  Future<Map<String, int>> getClientPriceMap(String clientName) async {
    return ClientPriceIndex().pricesForClient(clientName);
  }
}