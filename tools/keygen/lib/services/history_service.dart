import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sale_record.dart';

typedef PreferencesProvider = Future<SharedPreferences> Function();

class HistoryService {
  HistoryService({PreferencesProvider? preferencesProvider})
    : _preferencesProvider =
          preferencesProvider ?? SharedPreferences.getInstance;

  static const String _storageKey = 'keygen_sales_history_v1';
  static const int _formatVersion = 1;
  static const int _maximumRecords = 10000;

  final PreferencesProvider _preferencesProvider;

  Future<List<SaleRecord>> load() async {
    final prefs = await _preferencesProvider();
    final stored = prefs.getString(_storageKey);
    if (stored == null) return const [];
    final Object? decoded;
    try {
      decoded = jsonDecode(stored);
    } on FormatException {
      throw const HistoryException(
        'L’historique enregistré est illisible. Exportez-le avant toute action.',
      );
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != _formatVersion ||
        decoded['records'] is! List) {
      throw const HistoryException(
        'Le format de l’historique enregistré n’est pas pris en charge.',
      );
    }
    final entries = decoded['records'] as List<Object?>;
    if (entries.length > _maximumRecords) {
      throw const HistoryException('L’historique dépasse la limite autorisée.');
    }
    try {
      return entries.map(SaleRecord.fromJson).toList()
        ..sort((left, right) => right.createdAt.compareTo(left.createdAt));
    } on FormatException {
      throw const HistoryException(
        'Une vente de l’historique enregistré est invalide.',
      );
    }
  }

  Future<SaleSaveResult> saveSale(SaleRecord sale) async {
    final records = await load();
    for (final record in records) {
      if (record.requestCode == sale.requestCode) {
        return SaleSaveResult(record, alreadyGenerated: true);
      }
    }
    if (records.length >= _maximumRecords) {
      throw const HistoryException('La limite de ventes est atteinte.');
    }
    final updated = [sale, ...records];
    await _save(updated);
    return SaleSaveResult(sale, alreadyGenerated: false);
  }

  Future<void> deleteSale(RequestCode requestCode) async {
    final records = await load();
    final updated = records
        .where((record) => record.requestCode != requestCode)
        .toList();
    if (updated.length == records.length) return;
    await _save(updated);
  }

  int totalCollected(List<SaleRecord> records) {
    return records.fold(0, (total, sale) => total + sale.paidAmount);
  }

  List<SaleRecord> search(List<SaleRecord> records, String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return records;
    return records.where((record) {
      return record.clientName.toLowerCase().contains(normalized) ||
          record.requestCode.formatted.toLowerCase().contains(normalized) ||
          record.activationKey.value.toLowerCase().contains(normalized) ||
          record.note.toLowerCase().contains(normalized);
    }).toList();
  }

  String exportCsv(List<SaleRecord> records) {
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm', 'fr_FR');
    final rows = <List<String>>[
      ['date', 'client', 'code_demande', 'prix_fcfa', 'cle_activation', 'note'],
      ...records.map(
        (record) => [
          dateFormat.format(record.createdAt.toLocal()),
          record.clientName,
          record.requestCode.formatted,
          record.paidAmount.toString(),
          record.activationKey.value,
          record.note,
        ],
      ),
    ];
    return '\uFEFF${rows.map((row) => row.map(_escapeCsv).join(';')).join('\r\n')}';
  }

  String exportJson(List<SaleRecord> records) {
    return const JsonEncoder.withIndent('  ').convert({
      'version': _formatVersion,
      'records': records.map((record) => record.toJson()).toList(),
    });
  }

  Future<int> importJson(String json) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw const HistoryException('Le fichier d’historique est invalide.');
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != _formatVersion ||
        decoded['records'] is! List) {
      throw const HistoryException(
        'Le format du fichier d’historique n’est pas pris en charge.',
      );
    }
    final imported = decoded['records'] as List<Object?>;
    if (imported.length > _maximumRecords) {
      throw const HistoryException('Le fichier contient trop de ventes.');
    }
    final parsed = <SaleRecord>[];
    try {
      parsed.addAll(imported.map(SaleRecord.fromJson));
    } on FormatException {
      throw const HistoryException('Le fichier contient une vente invalide.');
    }
    final merged = <String, SaleRecord>{};
    for (final record in [...parsed, ...await load()]) {
      merged.putIfAbsent(record.requestCode.value, () => record);
    }
    if (merged.length > _maximumRecords) {
      throw const HistoryException('L’historique dépasse la limite autorisée.');
    }
    await _save(merged.values.toList());
    return parsed.length;
  }

  Future<void> _save(List<SaleRecord> records) async {
    final prefs = await _preferencesProvider();
    final saved = await prefs.setString(
      _storageKey,
      jsonEncode({
        'version': _formatVersion,
        'records': records.map((record) => record.toJson()).toList(),
      }),
    );
    if (!saved) {
      throw const HistoryException('Impossible d’enregistrer l’historique.');
    }
  }

  String _escapeCsv(String value) => '"${value.replaceAll('"', '""')}"';
}

class SaleSaveResult {
  const SaleSaveResult(this.record, {required this.alreadyGenerated});

  final SaleRecord record;
  final bool alreadyGenerated;
}

class HistoryException implements Exception {
  const HistoryException(this.message);

  final String message;
}
