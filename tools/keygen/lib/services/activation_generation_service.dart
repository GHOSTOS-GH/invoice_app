import 'package:license_core/license_core.dart';

import '../models/sale_record.dart';
import 'history_service.dart';

class ActivationGenerationService {
  ActivationGenerationService({
    required this.historyService,
    required this.seedProvider,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final HistoryService historyService;
  final Future<List<int>> Function() seedProvider;
  final DateTime Function() _clock;

  Future<SaleSaveResult> generate({
    required String requestCode,
    String clientName = '',
    int paidAmount = 0,
    String note = '',
  }) async {
    if (paidAmount < 0) {
      throw const FormatException('Le prix payé ne peut pas être négatif.');
    }
    final parsedCode = RequestCode.parse(requestCode);
    final current = await historyService.load();
    for (final record in current) {
      if (record.requestCode == parsedCode) {
        return SaleSaveResult(record, alreadyGenerated: true);
      }
    }

    final signer = LicenseSigner(await seedProvider());
    final key = await signer.sign(parsedCode);
    return historyService.saveSale(
      SaleRecord(
        createdAt: _clock().toUtc(),
        requestCode: parsedCode,
        activationKey: key,
        paidAmount: paidAmount,
        clientName: clientName.trim(),
        note: note.trim(),
      ),
    );
  }
}
