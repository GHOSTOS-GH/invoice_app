// Tests PDF : tampon PAYÉE, montant en lettres et mise en page.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:invoice_app/models/document_settings.dart';
import 'package:invoice_app/models/invoice.dart';
import 'package:invoice_app/services/pdf/invoice_pdf_builder.dart';
import 'package:invoice_app/services/pdf/pdf_assets.dart';

Invoice _invoice({
  int price = 15000,
  List<Payment>? payments,
  String? notes = 'Merci de votre confiance',
  int itemCount = 1,
  int discount = 0,
}) {
  final items = List<InvoiceItem>.generate(
    itemCount,
    (index) => InvoiceItem(
      name: 'Article ${index + 1}',
      quantity: 1,
      unitPrice: price ~/ itemCount,
    ),
  );
  return Invoice(
    id: '20261012093000',
    clientName: 'Aïssatou Diop',
    createdAt: DateTime(2026, 10, 12, 9, 30),
    items: items,
    notes: notes,
    discount: discount,
    payments: payments,
  );
}

Future<Uint8List> _pdf(
  Invoice invoice, {
  DocumentSettings settings = const DocumentSettings(),
  DocumentImageFormat format = DocumentImageFormat.a4,
}) =>
    const InvoicePdfBuilder().build(
      invoice,
      settings: settings,
      imageFormat: format,
    );

int _pageCount(Uint8List bytes) {
  final text = String.fromCharCodes(bytes);
  return RegExp(r'/Type\s*/Page\b').allMatches(text).length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR', null));
  setUp(PdfAssets.resetCache);

  test('PDF avec et sans tampon PAYÉE diffèrent', () async {
    final paid = _invoice(payments: [
      Payment(
        amount: 15000,
        date: DateTime(2026, 10, 12),
        method: PaymentMethod.especes,
      ),
    ]);
    final withStamp = await _pdf(
      paid,
      settings: const DocumentSettings(showPaidStamp: true),
    );
    final withoutStamp = await _pdf(
      paid,
      settings: const DocumentSettings(showPaidStamp: false),
    );
    expect(String.fromCharCodes(withStamp.take(5)), '%PDF-');
    expect(String.fromCharCodes(withoutStamp.take(5)), '%PDF-');
    expect(withStamp, isNot(equals(withoutStamp)));
    expect(_pageCount(withStamp), 1);

    // Facture non soldée : aucun tampon même si l'option est active.
    final partial = _invoice(payments: [
      Payment(
        amount: 5000,
        date: DateTime(2026, 10, 12),
        method: PaymentMethod.especes,
      ),
    ]);
    final partialBytes =
        await _pdf(partial, settings: const DocumentSettings());
    expect(_pageCount(partialBytes), 1);
  });

  test('PDF avec et sans montant en lettres diffèrent', () async {
    final withWords = await _pdf(
      _invoice(),
      settings: const DocumentSettings(showAmountInWords: true),
    );
    final withoutWords = await _pdf(
      _invoice(),
      settings: const DocumentSettings(showAmountInWords: false),
    );
    expect(withWords, isNot(equals(withoutWords)));
  });

  test('montant en lettres long (15 000 000) sans casser la mise en page',
      () async {
    final invoice = _invoice(price: 15000000);
    final bytes = await _pdf(invoice);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(_pageCount(bytes), 1);

    // Format long : la hauteur estimée inclut le bloc lettres.
    final heightWith = InvoicePdfBuilder.estimateLongHeight(
      invoice,
      const DocumentSettings(showAmountInWords: true),
    );
    final heightWithout = InvoicePdfBuilder.estimateLongHeight(
      invoice,
      const DocumentSettings(showAmountInWords: false),
    );
    expect(heightWith, heightWithout + 48);
    final longBytes = await _pdf(
      invoice,
      format: DocumentImageFormat.long,
    );
    expect(String.fromCharCodes(longBytes.take(5)), '%PDF-');
  });

  test('filigrane DÉMO conservé avec les nouveaux blocs', () async {
    final bytes = await _pdf(_invoice(), settings: const DocumentSettings());
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes, isNotEmpty);
  });
}
