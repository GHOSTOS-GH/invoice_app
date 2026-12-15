// lib/services/debt_service.dart
// Calculs des dettes clients, répartition des encaissements et export CSV.

import 'package:intl/intl.dart';

import '../models/invoice.dart';
import '../utils/formatters.dart';
import '../utils/text_utils.dart';

class DebtClient {
  final String name;
  final String? phone;
  final int totalDue;
  final int invoiceCount;
  final DateTime oldestDate;

  const DebtClient({
    required this.name,
    this.phone,
    required this.totalDue,
    required this.invoiceCount,
    required this.oldestDate,
  });

  int ageInDays([DateTime? now]) {
    final reference = now ?? DateTime.now();
    final start = DateTime(
      oldestDate.year,
      oldestDate.month,
      oldestDate.day,
    );
    final today = DateTime(reference.year, reference.month, reference.day);
    final days = today.difference(start).inDays;
    return days < 0 ? 0 : days;
  }
}

class DebtAllocation {
  final Invoice invoice;
  final int applied;
  final int newBalance;

  const DebtAllocation({
    required this.invoice,
    required this.applied,
    required this.newBalance,
  });

  bool get paid => newBalance <= 0;

  String get reference => invoice.id.length >= 6
      ? '#${invoice.id.substring(invoice.id.length - 6)}'
      : '#${invoice.id}';
}

class DebtAllocationResult {
  final List<DebtAllocation> allocations;
  final List<Invoice> updatedInvoices;
  final String? error;

  const DebtAllocationResult({
    this.allocations = const [],
    this.updatedInvoices = const [],
    this.error,
  });
}

abstract final class DebtService {
  static const int overdueDays = 30;

  /// Factures suivies avec un solde > 0 (archivées incluses, non suivies
  /// jamais comptées).
  static List<Invoice> debtInvoices(Iterable<Invoice> invoices) => invoices
      .where((inv) => inv.isPaymentTracked && inv.balance > 0)
      .toList(growable: false);

  static bool isOverdue(Invoice invoice, [DateTime? now]) {
    final reference = now ?? DateTime.now();
    final created = DateTime(
      invoice.createdAt.year,
      invoice.createdAt.month,
      invoice.createdAt.day,
    );
    final today = DateTime(reference.year, reference.month, reference.day);
    return today.difference(created).inDays > overdueDays;
  }

  static int ageInDays(DateTime date, [DateTime? now]) {
    final reference = now ?? DateTime.now();
    final start = DateTime(date.year, date.month, date.day);
    final today = DateTime(reference.year, reference.month, reference.day);
    final days = today.difference(start).inDays;
    return days < 0 ? 0 : days;
  }

  static List<DebtClient> byClient(
    Iterable<Invoice> invoices, {
    Map<String, String?> phones = const {},
  }) {
    final map = <String, DebtClient>{};
    for (final invoice in debtInvoices(invoices)) {
      final key = normalizeKey(invoice.clientName);
      if (key.isEmpty) continue;
      final existing = map[key];
      final balance = invoice.balance;
      if (existing == null) {
        map[key] = DebtClient(
          name: invoice.clientName,
          phone: phones[key],
          totalDue: balance,
          invoiceCount: 1,
          oldestDate: invoice.createdAt,
        );
      } else {
        map[key] = DebtClient(
          name: existing.name,
          phone: existing.phone,
          totalDue: existing.totalDue + balance,
          invoiceCount: existing.invoiceCount + 1,
          oldestDate: invoice.createdAt.isBefore(existing.oldestDate)
              ? invoice.createdAt
              : existing.oldestDate,
        );
      }
    }
    return map.values.toList(growable: false);
  }

  static List<DebtClient> byAmount(List<DebtClient> clients) =>
      List<DebtClient>.from(clients)
        ..sort((a, b) => b.totalDue.compareTo(a.totalDue));

  static List<DebtClient> byAge(List<DebtClient> clients) =>
      List<DebtClient>.from(clients)
        ..sort((a, b) => a.oldestDate.compareTo(b.oldestDate));

  /// Répartit [amount] sur les factures les plus anciennes d'abord.
  /// Refuse un montant <= 0 ou supérieur au solde total.
  static DebtAllocationResult allocate({
    required List<Invoice> invoices,
    required int amount,
    required PaymentMethod method,
    DateTime? date,
    String? note,
  }) {
    final target = List<Invoice>.from(debtInvoices(invoices))
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final totalDue = target.fold<int>(0, (sum, inv) => sum + inv.balance);
    if (amount <= 0) {
      return const DebtAllocationResult(
        error: 'Montant obligatoire (entier supérieur à 0)',
      );
    }
    if (amount > totalDue) {
      return DebtAllocationResult(
        error:
            'Le montant dépasse le solde total (${formatCurrency(totalDue)})',
      );
    }

    var remaining = amount;
    final allocations = <DebtAllocation>[];
    final updated = <Invoice>[];
    final now = date ?? DateTime.now();
    for (final invoice in target) {
      if (remaining <= 0) break;
      final due = invoice.balance;
      final applied = remaining < due ? remaining : due;
      remaining -= applied;
      final newBalance = due - applied;
      allocations.add(
        DebtAllocation(
          invoice: invoice,
          applied: applied,
          newBalance: newBalance,
        ),
      );
      updated.add(
        invoice.copyWith(
          payments: <Payment>[
            ...?invoice.payments,
            Payment(
              amount: applied,
              date: now,
              method: method,
              note: note,
            ),
          ],
        ),
      );
    }
    return DebtAllocationResult(
      allocations: allocations,
      updatedInvoices: updated,
    );
  }

  /// Message de rappel à partir du modèle (variables {client} {montant}
  /// {nombre} {refs} {boutique}).
  static String buildReminder({
    required String template,
    required String client,
    required int amount,
    required int count,
    required Iterable<String> references,
    required String shopName,
  }) {
    final refs = references.join(', ');
    return template
        .replaceAll('{client}', client)
        .replaceAll('{montant}', formatNumber(amount, sep: ' '))
        .replaceAll('{nombre}', '$count')
        .replaceAll('{refs}', refs)
        .replaceAll('{boutique}', shopName);
  }

  static String debtsToCsv(List<DebtClient> clients, [DateTime? now]) {
    final dateFormat = DateFormat('dd/MM/yyyy', 'fr_FR');
    final rows = <List<String>>[
      [
        'Client',
        'Solde',
        'Nombre de factures',
        'Plus ancienne date',
        'Âge (jours)',
      ],
    ];
    for (final client in clients) {
      rows.add([
        client.name,
        '${client.totalDue}',
        '${client.invoiceCount}',
        dateFormat.format(client.oldestDate),
        '${client.ageInDays(now)}',
      ]);
    }
    return rows.map((row) => row.map(_escape).join(';')).join('\r\n');
  }

  static String _escape(String field) {
    if (field.contains(';') ||
        field.contains('"') ||
        field.contains('\n') ||
        field.contains('\r')) {
      return '"${field.replaceAll('"', '""')}"';
    }
    return field;
  }
}
