// lib/state/history_filter_request.dart
// Canal léger entre l'Accueil et l'Historique : demande de filtre initial.

import 'package:flutter/foundation.dart';

import '../models/invoice.dart';
import '../screens/history_screen.dart';

class HistoryFilterRequest {
  final Set<InvoiceStatus> statuses;
  final PaymentFilter payment;
  final bool onlyProvisional;

  const HistoryFilterRequest({
    this.statuses = const <InvoiceStatus>{},
    this.payment = PaymentFilter.all,
    this.onlyProvisional = false,
  });
}

/// L'Accueil dépose une demande ; l'Historique la consomme puis la remet à null.
final ValueNotifier<HistoryFilterRequest?> historyFilterRequest =
    ValueNotifier<HistoryFilterRequest?>(null);




void requestHistoryFilter(HistoryFilterRequest request) {
  historyFilterRequest.value = request;
}
