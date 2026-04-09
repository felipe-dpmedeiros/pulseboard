import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/statement_import.dart';
import '../../models/transaction.dart';
import '../../providers/finance_provider.dart';
import '../../providers/statement_import_provider.dart';

class StatementImportScreen extends StatefulWidget {
  const StatementImportScreen({super.key});

  @override
  State<StatementImportScreen> createState() => _StatementImportScreenState();
}

class _StatementImportScreenState extends State<StatementImportScreen> {
  final TextEditingController _rawController = TextEditingController();
  StatementSourceFormat _format = StatementSourceFormat.pastedText;

  @override
  void dispose() {
    _rawController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StatementImportProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Importar Extrato'),
        actions: [
          IconButton(
            onPressed: provider.loading ? null : _pickAndParseFile,
            tooltip: 'Importar arquivo',
            icon: const Icon(Icons.upload_file_outlined),
          ),
          IconButton(
            onPressed: provider.loading
                ? null
                : () {
                    _rawController.clear();
                    context.read<StatementImportProvider>().clearCurrent();
                  },
            tooltip: 'Limpar',
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          Text(
            'Cole seu extrato em texto ou importe CSV/OFX/QIF/PDF (OCR local).',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          SegmentedButton<StatementSourceFormat>(
            segments: const [
              ButtonSegment(
                value: StatementSourceFormat.pastedText,
                label: Text('Texto'),
                icon: Icon(Icons.content_paste),
              ),
              ButtonSegment(
                value: StatementSourceFormat.csv,
                label: Text('CSV'),
                icon: Icon(Icons.table_chart_outlined),
              ),
              ButtonSegment(
                value: StatementSourceFormat.ofx,
                label: Text('OFX'),
                icon: Icon(Icons.account_balance_outlined),
              ),
              ButtonSegment(
                value: StatementSourceFormat.qif,
                label: Text('QIF'),
                icon: Icon(Icons.description_outlined),
              ),
              ButtonSegment(
                value: StatementSourceFormat.pdfOcr,
                label: Text('PDF OCR'),
                icon: Icon(Icons.picture_as_pdf_outlined),
              ),
            ],
            selected: {_format},
            onSelectionChanged: (selection) {
              setState(() => _format = selection.first);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _rawController,
            minLines: 8,
            maxLines: 16,
            decoration: const InputDecoration(
              labelText: 'Extrato bruto',
              hintText: 'Ex: 03/04/2026 PIX MERCADO 129,90',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: provider.loading ? null : _parseRaw,
                  icon: provider.loading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_fix_high_outlined),
                  label: const Text('Analisar'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (provider.currentBatch != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resultado da importacao',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text('Itens lidos: ${provider.items.length}'),
                    Text('Validos: ${provider.validItemsCount}'),
                    Text('Aprovados: ${provider.approvedItemsCount}'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: provider.loading
                              ? null
                              : () => context
                                  .read<StatementImportProvider>()
                                  .approveAllValid(),
                          icon: const Icon(Icons.done_all_outlined),
                          label: const Text('Aprovar validos'),
                        ),
                        FilledButton.icon(
                          onPressed: provider.loading ||
                                  provider.approvedItemsCount == 0
                              ? null
                              : _confirmImport,
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('Confirmar importacao'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (provider.items.isNotEmpty) ...[
            Text(
              'Itens detectados',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final item in provider.items)
              Card(
                child: CheckboxListTile(
                  value: item.approved,
                  onChanged: item.isValid
                      ? (value) => context
                          .read<StatementImportProvider>()
                          .toggleApproved(item.id, value ?? false)
                      : null,
                  title: Text(item.title ?? '(sem titulo)'),
                  subtitle: Text(
                    _buildItemSubtitle(item),
                  ),
                  secondary: _itemIcon(item),
                  isThreeLine: true,
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ),
          ],
          const SizedBox(height: 12),
          if (provider.recentBatches.isNotEmpty)
            ExpansionTile(
              title: const Text('Historico recente de importacoes'),
              children: [
                for (final batch in provider.recentBatches.take(10))
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(
                      '${batch.sourceFormat.name} - ${batch.confirmedCount}/${batch.parsedCount}',
                    ),
                    subtitle: Text(
                      '${batch.createdAt.day}/${batch.createdAt.month}/${batch.createdAt.year} - ${batch.status.name}',
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  String _buildItemSubtitle(StatementImportItem item) {
    final type = item.type?.name ?? '-';
    final amount = item.amount?.toStringAsFixed(2) ?? '-';
    final date = item.date == null
        ? '-'
        : '${item.date!.day}/${item.date!.month}/${item.date!.year}';
    final category = item.category?.name ?? '-';
    final confidence = ((item.confidence ?? 0) * 100).toStringAsFixed(0);

    return 'Tipo: $type | Valor: R\$ $amount\nData: $date | Categoria: $category | Confianca: $confidence%';
  }

  Widget _itemIcon(StatementImportItem item) {
    if (!item.isValid) {
      return const Icon(Icons.error_outline, color: Colors.orange);
    }

    if (item.type == TransactionType.income) {
      return const Icon(Icons.south_west, color: Colors.green);
    }

    return const Icon(Icons.north_east, color: Colors.redAccent);
  }

  Future<void> _parseRaw() async {
    final raw = _rawController.text.trim();
    if (raw.isEmpty && _format != StatementSourceFormat.pdfOcr) {
      return;
    }

    final provider = context.read<StatementImportProvider>();
    await provider.parseRawInput(
      rawInput: raw,
      format: _format,
    );

    if (!mounted) {
      return;
    }

    if (provider.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nenhum item identificado. Revise o formato do arquivo/texto e tente novamente.',
          ),
        ),
      );
    }
  }

  Future<void> _pickAndParseFile() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: ['csv', 'ofx', 'ofc', 'qif', 'pdf', 'txt'],
    );

    if (!mounted) {
      return;
    }

    final file = result?.files.single;
    final path = file?.path;
    if (path == null || path.isEmpty) {
      return;
    }

    final extension = path.split('.').last.toLowerCase();
    final provider = context.read<StatementImportProvider>();

    if (extension == 'pdf') {
      setState(() => _format = StatementSourceFormat.pdfOcr);
      await provider.parsePdfFile(path);
      if (!mounted) {
        return;
      }
      if (provider.items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'PDF sem texto reconhecivel. Tente outro arquivo com melhor qualidade.',
            ),
          ),
        );
      }
      return;
    }

    final input = await _readTextFileWithFallback(path);
    if (!mounted) {
      return;
    }

    final sourceFormat = switch (extension) {
      'csv' => StatementSourceFormat.csv,
      'ofx' || 'ofc' => StatementSourceFormat.ofx,
      'qif' => StatementSourceFormat.qif,
      _ => StatementSourceFormat.pastedText,
    };

    setState(() {
      _format = sourceFormat;
      _rawController.text = input;
    });

    await provider.parseRawInput(rawInput: input, format: sourceFormat);
    if (!mounted) {
      return;
    }

    if (provider.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nenhum item identificado no arquivo. Verifique separadores e colunas.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmImport() async {
    final financeProvider = context.read<FinanceProvider>();
    final imported = await context
        .read<StatementImportProvider>()
        .confirmImport(financeProvider);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('Importacao concluida. Itens inseridos: $imported')),
    );
  }

  Future<String> _readTextFileWithFallback(String path) async {
    final bytes = await File(path).readAsBytes();
    try {
      return utf8.decode(bytes);
    } catch (_) {
      return latin1.decode(bytes, allowInvalid: true);
    }
  }
}
