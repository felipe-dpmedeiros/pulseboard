import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../database/statement_import_dao.dart';
import '../database/transaction_dao.dart';
import '../models/statement_import.dart';
import '../models/transaction.dart';
import '../models/transaction_draft.dart';
import '../services/statement/statement_hash_service.dart';
import '../services/statement/statement_parser_service.dart';
import 'finance_provider.dart';

class StatementImportProvider extends ChangeNotifier {
  StatementImportProvider({
    StatementImportDao? importDao,
    TransactionDao? transactionDao,
    StatementParserService? parserService,
    StatementHashService? hashService,
    Uuid? uuid,
  })  : _importDao = importDao ?? const StatementImportDao(),
        _transactionDao = transactionDao ?? const TransactionDao(),
        _parserService = parserService ?? StatementParserService(),
        _hashService = hashService ?? const StatementHashService(),
        _uuid = uuid ?? const Uuid();

  final StatementImportDao _importDao;
  final TransactionDao _transactionDao;
  final StatementParserService _parserService;
  final StatementHashService _hashService;
  final Uuid _uuid;

  bool _loading = false;
  String _rawInput = '';
  StatementSourceFormat _format = StatementSourceFormat.pastedText;
  StatementImportBatch? _currentBatch;
  List<StatementImportItem> _items = <StatementImportItem>[];
  List<StatementImportBatch> _recentBatches = <StatementImportBatch>[];
  int _validItemsCount = 0;
  int _approvedItemsCount = 0;

  bool get loading => _loading;
  String get rawInput => _rawInput;
  StatementSourceFormat get format => _format;
  StatementImportBatch? get currentBatch => _currentBatch;
  List<StatementImportItem> get items => List.unmodifiable(_items);
  List<StatementImportBatch> get recentBatches =>
      List.unmodifiable(_recentBatches);

  int get validItemsCount => _validItemsCount;
  int get approvedItemsCount => _approvedItemsCount;

  Future<void> loadRecentBatches() async {
    _recentBatches = await _importDao.getRecentBatches();
    notifyListeners();
  }

  Future<void> parseRawInput({
    required String rawInput,
    required StatementSourceFormat format,
  }) async {
    _loading = true;
    notifyListeners();

    try {
      _rawInput = rawInput;
      _format = format;

      final batchId = _uuid.v4();
      final parsed = await _parserService.parse(
        batchId: batchId,
        rawInput: rawInput,
        format: format,
      );

      final batch = StatementImportBatch(
        id: batchId,
        createdAt: DateTime.now(),
        sourceFormat: format,
        rawInput: rawInput,
        parsedCount: parsed.length,
        confirmedCount: 0,
        status: ImportBatchStatus.pending,
      );

      _currentBatch = batch;
      _items = parsed;
      _recomputeItemCounters();

      await _importDao.upsertBatch(batch);
      await _importDao.replaceItems(batchId: batch.id, items: parsed);
      _recentBatches = await _importDao.getRecentBatches();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> parsePdfFile(String filePath) async {
    final extracted = await _parserService.extractTextFromPdf(filePath);
    if (extracted.trim().isEmpty) {
      _rawInput = '';
      _format = StatementSourceFormat.pdfOcr;
      _currentBatch = null;
      _items = <StatementImportItem>[];
      _recomputeItemCounters();
      notifyListeners();
      return;
    }

    await parseRawInput(
      rawInput: extracted,
      format: StatementSourceFormat.pdfOcr,
    );
  }

  void updateItem(StatementImportItem item) {
    final index = _items.indexWhere((current) => current.id == item.id);
    if (index == -1) {
      return;
    }
    _items[index] = item;
    _recomputeItemCounters();
    notifyListeners();
  }

  void toggleApproved(String itemId, bool approved) {
    final index = _items.indexWhere((item) => item.id == itemId);
    if (index == -1) {
      return;
    }
    _items[index] = _items[index].copyWith(approved: approved);
    _recomputeItemCounters();
    notifyListeners();
  }

  void approveAllValid() {
    _items = _items
        .map((item) => item.copyWith(approved: item.isValid))
        .toList(growable: false);
    _recomputeItemCounters();
    notifyListeners();
  }

  Future<int> confirmImport(FinanceProvider financeProvider) async {
    final batch = _currentBatch;
    if (batch == null) {
      return 0;
    }

    _loading = true;
    notifyListeners();

    try {
      final itemIndexById = <String, int>{
        for (var i = 0; i < _items.length; i++) _items[i].id: i,
      };

      final approvedItems =
          _items.where((item) => item.approved && item.isValid).toList(
                growable: false,
              );
      final hashByItemId = <String, String>{
        for (final item in approvedItems)
          item.id: _hashService.buildHash(
            date: item.date!,
            amount: item.amount!,
            title: item.title!,
            type: item.type!.name,
            sourceRef: batch.id,
          ),
      };
      final existingByHash =
          await _transactionDao.findExistingTransactionIdsByExternalHashes(
        hashByItemId.values,
      );

      var importedCount = 0;
      for (var i = 0; i < approvedItems.length; i++) {
        final item = approvedItems[i];
        final hash = hashByItemId[item.id]!;
        final existingId = existingByHash[hash];

        if (existingId != null) {
          final idx = itemIndexById[item.id];
          if (idx != null) {
            _items[idx] = _items[idx].copyWith(
              createdTransactionId: existingId,
              errorMessage: 'Duplicada - ignorada',
            );
          }
          continue;
        }

        await financeProvider.addTransactionDraft(
          TransactionDraft(
            title: item.title!,
            amount: item.amount!,
            type: item.type!,
            category: item.category ?? FinanceCategory.other,
            date: item.date!,
            rawDescription: item.lineRaw,
            sourceType: TransactionSourceType.statementImport,
            sourceRef: batch.id,
            confidenceScore: item.confidence,
          ),
          externalHashOverride: hash,
          notify: false,
        );

        importedCount++;
        final idx = itemIndexById[item.id];
        if (idx != null) {
          _items[idx] = _items[idx].copyWith(approved: true);
        }
      }

      _recomputeItemCounters();

      final updatedBatch = batch.copyWith(
        confirmedCount: importedCount,
        status: ImportBatchStatus.completed,
      );
      _currentBatch = updatedBatch;

      await _importDao.upsertBatch(updatedBatch);
      await _importDao.replaceItems(batchId: updatedBatch.id, items: _items);
      _recentBatches = await _importDao.getRecentBatches();
      await financeProvider.loadData();

      return importedCount;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void clearCurrent() {
    _rawInput = '';
    _items = <StatementImportItem>[];
    _currentBatch = null;
    _recomputeItemCounters();
    notifyListeners();
  }

  void _recomputeItemCounters() {
    var valid = 0;
    var approvedValid = 0;

    for (final item in _items) {
      if (!item.isValid) {
        continue;
      }

      valid++;
      if (item.approved) {
        approvedValid++;
      }
    }

    _validItemsCount = valid;
    _approvedItemsCount = approvedValid;
  }
}
