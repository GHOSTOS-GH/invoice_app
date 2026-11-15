import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../models/sale_record.dart';
import '../services/history_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.service,
    required this.revision,
    required this.onChanged,
    this.onShareFile,
  });

  final HistoryService service;
  final int revision;
  final VoidCallback onChanged;
  final Future<void> Function(Uint8List bytes, String name, String mimeType)?
  onShareFile;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchController = TextEditingController();
  List<SaleRecord> _records = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final records = await widget.service.load();
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } on HistoryException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de lire l’historique.';
        _loading = false;
      });
    }
  }

  Future<void> _delete(SaleRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette vente ?'),
        content: const Text('Cette action est définitive.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) return;
    try {
      await widget.service.deleteSale(record.requestCode);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      widget.onChanged();
    } on HistoryException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de supprimer cette vente.');
    }
  }

  Future<void> _copy(SaleRecord record) async {
    try {
      await Clipboard.setData(ClipboardData(text: record.activationKey.value));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Clé copiée.')));
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de copier la clé.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'La fonction de copie est indisponible.');
    }
  }

  Future<void> _exportCsv() async {
    try {
      await _shareFile(
        Uint8List.fromList(utf8.encode(widget.service.exportCsv(_records))),
        'historique-facturier.csv',
        'text/csv',
      );
      if (!mounted) return;
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de partager le CSV.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'La feuille de partage est indisponible.');
    }
  }

  Future<void> _exportJson() async {
    try {
      await _shareFile(
        Uint8List.fromList(utf8.encode(widget.service.exportJson(_records))),
        'historique-facturier.json',
        'application/json',
      );
      if (!mounted) return;
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de partager le JSON.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'La feuille de partage est indisponible.');
    }
  }

  Future<void> _importJson() async {
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choisir un historique Facturier',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (!mounted) return;
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final count = await widget.service.importJson(utf8.decode(bytes));
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      widget.onChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$count vente(s) importée(s) ou déjà présente(s).'),
        ),
      );
    } on HistoryException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on FormatException {
      if (!mounted) return;
      setState(
        () => _error = 'Le fichier sélectionné n’est pas un JSON valide.',
      );
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de lire le fichier sélectionné.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'La sélection de fichier est indisponible.');
    }
  }

  Future<void> _shareFile(Uint8List bytes, String name, String mimeType) async {
    final onShareFile = widget.onShareFile;
    if (onShareFile != null) {
      await onShareFile(bytes, name, mimeType);
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, name: name, mimeType: mimeType)],
        fileNameOverrides: [name],
        title: name,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleRecords = widget.service.search(
      _records,
      _searchController.text,
    );
    final total = widget.service.totalCollected(_records);
    final amountFormat = NumberFormat.decimalPattern('fr_FR');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            title: const Text('Total encaissé'),
            subtitle: Text('${amountFormat.format(total)} FCFA'),
            leading: const Icon(Icons.payments_outlined),
          ),
        ),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Rechercher client, code ou clé',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _exportCsv,
              icon: const Icon(Icons.table_view_outlined),
              label: const Text('Exporter CSV'),
            ),
            OutlinedButton.icon(
              onPressed: _exportJson,
              icon: const Icon(Icons.ios_share_outlined),
              label: const Text('Exporter JSON'),
            ),
            OutlinedButton.icon(
              onPressed: _importJson,
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Importer JSON'),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (visibleRecords.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Aucune vente à afficher.')),
          )
        else
          for (final record in visibleRecords)
            _SaleCard(
              record: record,
              onCopy: () => _copy(record),
              onDelete: () => _delete(record),
            ),
      ],
    );
  }
}

class _SaleCard extends StatelessWidget {
  const _SaleCard({
    required this.record,
    required this.onCopy,
    required this.onDelete,
  });

  final SaleRecord record;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat(
      'dd/MM/yyyy HH:mm',
      'fr_FR',
    ).format(record.createdAt.toLocal());
    final amount = NumberFormat.decimalPattern(
      'fr_FR',
    ).format(record.paidAmount);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              record.clientName.isEmpty ? 'Client sans nom' : record.clientName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(date),
            Text('Code : ${record.requestCode.formatted}'),
            Text('Prix : $amount FCFA'),
            if (record.note.isNotEmpty) Text('Note : ${record.note}'),
            const SizedBox(height: 4),
            SelectableText(record.activationKey.value),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy),
                  label: const Text('Recopier'),
                ),
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Supprimer la vente',
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
