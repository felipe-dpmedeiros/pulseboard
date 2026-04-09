import 'dart:math';

import 'package:uuid/uuid.dart';

import '../../models/statement_import.dart';
import '../../models/transaction.dart';
import 'pdf_ocr_service.dart';

class StatementParserService {
  StatementParserService({
    PdfOcrService? pdfOcrService,
    Uuid? uuid,
  })  : _pdfOcrService = pdfOcrService ?? const PdfOcrService(),
        _uuid = uuid ?? const Uuid();

  final PdfOcrService _pdfOcrService;
  final Uuid _uuid;

  Future<String> extractTextFromPdf(String filePath) {
    return _pdfOcrService.extractText(filePath);
  }

  Future<List<StatementImportItem>> parse({
    required String batchId,
    required String rawInput,
    required StatementSourceFormat format,
  }) async {
    switch (format) {
      case StatementSourceFormat.csv:
        return _parseCsv(batchId: batchId, rawInput: rawInput);
      case StatementSourceFormat.ofx:
        return _parseOfx(batchId: batchId, rawInput: rawInput);
      case StatementSourceFormat.qif:
        return _parseQif(batchId: batchId, rawInput: rawInput);
      case StatementSourceFormat.pdfOcr:
      case StatementSourceFormat.pastedText:
        return _parseSmartText(batchId: batchId, rawInput: rawInput);
    }
  }

  List<StatementImportItem> _parseSmartText({
    required String batchId,
    required String rawInput,
  }) {
    if (_looksLikeOfx(rawInput)) {
      return _parseOfx(batchId: batchId, rawInput: rawInput);
    }

    if (_looksLikeQif(rawInput)) {
      return _parseQif(batchId: batchId, rawInput: rawInput);
    }

    if (_looksLikeCsv(rawInput)) {
      final parsed = _parseCsv(batchId: batchId, rawInput: rawInput);
      if (parsed.any((item) => item.isValid)) {
        return parsed;
      }
    }

    return _parsePlainText(batchId: batchId, rawInput: rawInput);
  }

  List<StatementImportItem> _parsePlainText({
    required String batchId,
    required String rawInput,
  }) {
    final lines = rawInput
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    return lines
        .map((line) => _parseLine(batchId: batchId, line: line))
        .toList();
  }

  List<StatementImportItem> _parseCsv({
    required String batchId,
    required String rawInput,
  }) {
    final lines = rawInput
        .split(RegExp(r'\r?\n'))
        .map((line) => line.replaceFirst('\uFEFF', ''))
        .where((line) => line.trim().isNotEmpty)
        .toList(growable: false);

    if (lines.isEmpty) {
      return const <StatementImportItem>[];
    }

    final delimiter = _detectCsvDelimiterFromLines(lines);
    final rows = lines.map((line) => _splitCsvLine(line, delimiter)).toList();
    if (rows.isEmpty) {
      return const <StatementImportItem>[];
    }

    final headerRowIndex = _findHeaderRowIndex(rows);
    final hasHeader = headerRowIndex >= 0;
    final headerRow = hasHeader ? rows[headerRowIndex] : const <String>[];

    final dateIndex = hasHeader
        ? _findHeaderIndex(
            headerRow,
            const ['data lancamento', 'data', 'date', 'dt', 'posted'],
          )
        : _findLikelyDateColumn(rows);
    final historyIndex = hasHeader
        ? _findHeaderIndex(
            headerRow,
            const ['historico', 'history', 'memo'],
          )
        : -1;
    final descriptionIndex = hasHeader
        ? _findHeaderIndex(
            headerRow,
            const [
              'descricao',
              'description',
              'detalhe',
              'complemento',
              'name'
            ],
          )
        : -1;
    final titleIndex =
        hasHeader ? _findHeaderIndex(headerRow, const ['titulo', 'title']) : -1;
    final amountIndex = hasHeader
        ? _findHeaderIndex(
            headerRow,
            const ['valor', 'amount', 'vlr', 'movimento'],
          )
        : _findLikelyAmountColumn(rows);
    final debitIndex =
        hasHeader ? _findHeaderIndex(headerRow, const ['debito', 'debit']) : -1;
    final creditIndex = hasHeader
        ? _findHeaderIndex(headerRow, const ['credito', 'credit'])
        : -1;
    final typeIndex =
        hasHeader ? _findHeaderIndex(headerRow, const ['tipo', 'type']) : -1;

    final startAt = hasHeader ? headerRowIndex + 1 : 0;
    final result = <StatementImportItem>[];

    for (var i = startAt; i < lines.length; i++) {
      final rawLine = lines[i].trim();
      final cells = rows[i];
      if (cells.every((cell) => cell.trim().isEmpty)) {
        continue;
      }

      if (cells.length < 2 || _isLikelyCsvMetadataRow(cells)) {
        continue;
      }

      final date = _resolveCsvDate(cells, dateIndex, rawLine);

      var amountAndType = _parseAmountFromDebitCredit(
        debitRaw: _cellAt(cells, debitIndex),
        creditRaw: _cellAt(cells, creditIndex),
      );
      if (amountAndType.amount == null) {
        amountAndType = _parseAmountAndType(_cellAt(cells, amountIndex));
      }
      if (amountAndType.amount == null) {
        amountAndType = _parseAmountAndType(rawLine);
      }

      final typeFromCell = _parseTypeFromText(_cellAt(cells, typeIndex));
      if (typeFromCell != null) {
        amountAndType = amountAndType.copyWith(type: typeFromCell);
      } else {
        final typeFromLine = _parseTypeFromText(rawLine);
        if (typeFromLine != null) {
          amountAndType = amountAndType.copyWith(type: typeFromLine);
        }
      }

      final title = _buildCsvTitle(
        cells: cells,
        historyIndex: historyIndex,
        descriptionIndex: descriptionIndex,
        titleIndex: titleIndex,
        fallbackRawLine: rawLine,
      );

      if (date == null && amountAndType.amount == null && title.isEmpty) {
        continue;
      }

      final category = _guessCategory(title, amountAndType.type);

      result.add(
        StatementImportItem(
          id: _uuid.v4(),
          batchId: batchId,
          lineRaw: rawLine,
          title: title.isEmpty ? null : title,
          amount: amountAndType.amount,
          type: amountAndType.type,
          category: category,
          date: date,
          confidence: _confidence(
            title: title,
            amount: amountAndType.amount,
            date: date,
          ),
        ),
      );
    }

    if (result.isEmpty) {
      return _parsePlainText(batchId: batchId, rawInput: rawInput);
    }

    return result;
  }

  List<StatementImportItem> _parseQif({
    required String batchId,
    required String rawInput,
  }) {
    final lines = rawInput
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    if (lines.isEmpty) {
      return const <StatementImportItem>[];
    }

    final items = <StatementImportItem>[];
    final blockLines = <String>[];
    var dateRaw = '';
    var amountRaw = '';
    var payee = '';
    var memo = '';
    var typeRaw = '';

    void flushRecord() {
      if (blockLines.isEmpty) {
        return;
      }

      final lineRaw = blockLines.join(' | ');
      final date = _tryParseDate(dateRaw);
      final amountAndType = _parseAmountAndType(amountRaw);
      final typeFromCode = _parseTypeFromQif(typeRaw);
      final finalType = typeFromCode ?? amountAndType.type;

      final titleParts = <String>[];
      if (payee.trim().isNotEmpty) {
        titleParts.add(payee.trim());
      }
      if (memo.trim().isNotEmpty) {
        titleParts.add(memo.trim());
      }

      var title = titleParts.join(' - ').trim();
      if (title.isEmpty) {
        title = _extractTitle(lineRaw);
      }

      items.add(
        StatementImportItem(
          id: _uuid.v4(),
          batchId: batchId,
          lineRaw: lineRaw,
          title: title.isEmpty ? null : title,
          amount: amountAndType.amount,
          type: finalType,
          category: _guessCategory(title, finalType),
          date: date,
          confidence: _confidence(
            title: title,
            amount: amountAndType.amount,
            date: date,
          ),
        ),
      );

      blockLines.clear();
      dateRaw = '';
      amountRaw = '';
      payee = '';
      memo = '';
      typeRaw = '';
    }

    for (final line in lines) {
      if (line.startsWith('!')) {
        continue;
      }

      if (line == '^') {
        flushRecord();
        continue;
      }

      blockLines.add(line);
      if (line.length < 2) {
        continue;
      }

      final marker = line.substring(0, 1).toUpperCase();
      final payload = line.substring(1).trim();
      switch (marker) {
        case 'D':
          dateRaw = payload;
          break;
        case 'T':
          amountRaw = payload;
          break;
        case 'P':
          payee = payload;
          break;
        case 'M':
          memo = memo.isEmpty ? payload : '$memo $payload';
          break;
        case 'N':
          typeRaw = payload;
          break;
        default:
          break;
      }
    }

    flushRecord();

    if (items.isEmpty) {
      return _parsePlainText(batchId: batchId, rawInput: rawInput);
    }

    return items;
  }

  List<StatementImportItem> _parseOfx({
    required String batchId,
    required String rawInput,
  }) {
    final normalized = rawInput.replaceAll('\r', '\n');
    final blockRegex =
        RegExp(r'<STMTTRN>([\s\S]*?)</STMTTRN>', caseSensitive: false);
    final matches = blockRegex.allMatches(normalized).toList(growable: false);

    if (matches.isEmpty) {
      return _parsePlainText(batchId: batchId, rawInput: rawInput);
    }

    final items = <StatementImportItem>[];
    for (final match in matches) {
      final block = match.group(1) ?? '';
      final dateRaw = _extractTag(block, 'DTPOSTED');
      final amountRaw = _extractTag(block, 'TRNAMT');
      final memo = _extractTag(block, 'MEMO');
      final name = _extractTag(block, 'NAME');
      final typeRaw = _extractTag(block, 'TRNTYPE');

      final date = _tryParseOfxDate(dateRaw);
      final amountAndType = _parseAmountAndType(amountRaw);
      final finalType = _parseTypeFromOfx(typeRaw) ?? amountAndType.type;
      final title = (memo.isNotEmpty ? memo : name).trim();

      items.add(
        StatementImportItem(
          id: _uuid.v4(),
          batchId: batchId,
          lineRaw: block.trim(),
          title: title.isEmpty ? null : title,
          amount: amountAndType.amount,
          type: finalType,
          category: _guessCategory(title, finalType),
          date: date,
          confidence: _confidence(
              title: title, amount: amountAndType.amount, date: date),
        ),
      );
    }

    return items;
  }

  StatementImportItem _parseLine({
    required String batchId,
    required String line,
  }) {
    final date = _tryParseDate(line);
    final amountAndType = _parseAmountAndType(line);
    final title = _extractTitle(line);

    return StatementImportItem(
      id: _uuid.v4(),
      batchId: batchId,
      lineRaw: line,
      title: title.isEmpty ? null : title,
      amount: amountAndType.amount,
      type: amountAndType.type,
      category: _guessCategory(title, amountAndType.type),
      date: date,
      confidence: _confidence(
        title: title,
        amount: amountAndType.amount,
        date: date,
      ),
    );
  }

  DateTime? _tryParseDate(String input) {
    final text = input.trim();
    if (text.isEmpty) {
      return null;
    }

    final isoMatch =
        RegExp(r'(\d{4})[/-](\d{1,2})[/-](\d{1,2})').firstMatch(text);
    if (isoMatch != null) {
      final year = int.tryParse(isoMatch.group(1) ?? '');
      final month = int.tryParse(isoMatch.group(2) ?? '');
      final day = int.tryParse(isoMatch.group(3) ?? '');
      return _safeDate(year, month, day);
    }

    final brMatch =
        RegExp(r'(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})').firstMatch(text);
    if (brMatch != null) {
      final day = int.tryParse(brMatch.group(1) ?? '');
      final month = int.tryParse(brMatch.group(2) ?? '');
      final yearRaw = int.tryParse(brMatch.group(3) ?? '');
      final year =
          (yearRaw != null && yearRaw < 100) ? 2000 + yearRaw : yearRaw;
      return _safeDate(year, month, day);
    }

    return null;
  }

  DateTime? _tryParseOfxDate(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 8) {
      return null;
    }

    final year = int.tryParse(digits.substring(0, 4));
    final month = int.tryParse(digits.substring(4, 6));
    final day = int.tryParse(digits.substring(6, 8));

    if (year == null || month == null || day == null) {
      return null;
    }

    return DateTime(year, month, day);
  }

  _AmountAndType _parseAmountAndType(String input) {
    final amountRegex = RegExp(
      r'[-+]?\s*(?:R\$|US\$|\$|EUR)?\s*\(?\d{1,3}(?:[.,\s]\d{3})*(?:[.,]\d{1,2})?\)?|[-+]?\s*(?:R\$|US\$|\$|EUR)?\s*\(?\d+(?:[.,]\d{1,2})?\)?',
    );
    final matches = amountRegex.allMatches(input).toList(growable: false);
    if (matches.isEmpty) {
      return const _AmountAndType(amount: null, type: null);
    }

    final raw = matches.last.group(0) ?? '';
    final parsed = _parseLocalizedNumber(raw);
    if (parsed == null || parsed == 0) {
      return const _AmountAndType(amount: null, type: null);
    }

    final lowerInput = input.toLowerCase();
    final isNegative = parsed < 0 ||
        raw.contains('-') ||
        (raw.contains('(') && raw.contains(')')) ||
        lowerInput.contains('debito') ||
        lowerInput.contains('compra') ||
        lowerInput.contains('pagamento') ||
        lowerInput.contains('saque') ||
        lowerInput.contains('pix enviado') ||
        lowerInput.contains('transferencia enviada') ||
        lowerInput.contains('saida');

    final isPositive = parsed > 0 ||
        raw.contains('+') ||
        lowerInput.contains('credito') ||
        lowerInput.contains('salario') ||
        lowerInput.contains('pix recebido') ||
        lowerInput.contains('recebido') ||
        lowerInput.contains('deposito');

    final inferredType = isNegative
        ? TransactionType.expense
        : (isPositive ? TransactionType.income : null);

    return _AmountAndType(
      amount: parsed.abs(),
      type: inferredType,
    );
  }

  _AmountAndType _parseAmountFromDebitCredit({
    required String debitRaw,
    required String creditRaw,
  }) {
    final debit = _parseLocalizedNumber(debitRaw);
    if (debit != null && debit.abs() > 0) {
      return _AmountAndType(
        amount: debit.abs(),
        type: TransactionType.expense,
      );
    }

    final credit = _parseLocalizedNumber(creditRaw);
    if (credit != null && credit.abs() > 0) {
      return _AmountAndType(
        amount: credit.abs(),
        type: TransactionType.income,
      );
    }

    return const _AmountAndType(amount: null, type: null);
  }

  double? _parseLocalizedNumber(String input) {
    if (input.trim().isEmpty) {
      return null;
    }

    var cleaned = input
        .replaceAll(RegExp(r'R\$|US\$|EUR|\$', caseSensitive: false), '')
        .replaceAll(' ', '')
        .replaceAll('(', '-')
        .replaceAll(')', '')
        .replaceAll(RegExp(r'[^0-9,\.\-+]'), '');

    if (cleaned.isEmpty) {
      return null;
    }

    final negative = cleaned.startsWith('-');
    cleaned = cleaned.replaceAll('+', '').replaceAll('-', '');
    if (cleaned.isEmpty) {
      return null;
    }

    final commaIndex = cleaned.lastIndexOf(',');
    final dotIndex = cleaned.lastIndexOf('.');

    if (commaIndex >= 0 && dotIndex >= 0) {
      if (commaIndex > dotIndex) {
        cleaned = cleaned.replaceAll('.', '');
        cleaned = cleaned.replaceAll(',', '.');
      } else {
        cleaned = cleaned.replaceAll(',', '');
      }
    } else if (commaIndex >= 0) {
      final decimals = cleaned.length - commaIndex - 1;
      if (decimals <= 2) {
        cleaned = cleaned.replaceAll('.', '');
        cleaned = cleaned.replaceAll(',', '.');
      } else {
        cleaned = cleaned.replaceAll(',', '');
      }
    } else if (dotIndex >= 0) {
      final decimals = cleaned.length - dotIndex - 1;
      if (decimals > 2) {
        cleaned = cleaned.replaceAll('.', '');
      }
    }

    final parsed = double.tryParse(cleaned);
    if (parsed == null) {
      return null;
    }
    return negative ? -parsed : parsed;
  }

  TransactionType? _parseTypeFromText(String input) {
    final value = input.trim().toLowerCase();
    if (value.isEmpty) {
      return null;
    }

    if (value.contains('debit') ||
        value.contains('debito') ||
        value.contains('saida') ||
        value.contains('expense') ||
        value.contains('despesa')) {
      return TransactionType.expense;
    }

    if (value.contains('credit') ||
        value.contains('credito') ||
        value.contains('income') ||
        value.contains('receita') ||
        value.contains('entrada')) {
      return TransactionType.income;
    }

    return null;
  }

  TransactionType? _parseTypeFromOfx(String typeRaw) {
    switch (typeRaw.trim().toUpperCase()) {
      case 'CREDIT':
      case 'DEP':
      case 'DIRECTDEP':
        return TransactionType.income;
      case 'DEBIT':
      case 'PAYMENT':
      case 'POS':
      case 'ATM':
      case 'XFER':
        return TransactionType.expense;
      default:
        return null;
    }
  }

  String _extractTag(String block, String tag) {
    final regex = RegExp('<$tag>([^<\n\r]+)', caseSensitive: false);
    final match = regex.firstMatch(block);
    return (match?.group(1) ?? '').trim();
  }

  String _extractTitle(String line) {
    var title = line;
    title = title.replaceAll(RegExp(r'\d{4}[/-]\d{1,2}[/-]\d{1,2}'), ' ');
    title = title.replaceAll(RegExp(r'\d{1,2}[/-]\d{1,2}[/-]\d{2,4}'), ' ');
    title = title.replaceAll(
        RegExp(
            r'[-+]?\s*(?:R\$|US\$|\$|EUR)?\s*\(?\d{1,3}(?:[.,\s]\d{3})*(?:[.,]\d{1,2})?\)?'),
        ' ');
    title = title.replaceAll(RegExp(r'\s+'), ' ').trim();
    return title;
  }

  bool _looksLikeOfx(String rawInput) {
    final upper = rawInput.toUpperCase();
    return upper.contains('<OFX') ||
        upper.contains('<STMTTRN>') ||
        upper.contains('<BANKTRANLIST>');
  }

  bool _looksLikeQif(String rawInput) {
    final lines = rawInput
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    if (lines.isEmpty) {
      return false;
    }
    return lines.first.toUpperCase().startsWith('!TYPE:') ||
        lines.any((line) => line == '^');
  }

  bool _looksLikeCsv(String rawInput) {
    final lines = rawInput
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    if (lines.length < 2) {
      return false;
    }

    final delimiter = _detectCsvDelimiterFromLines(lines);
    var rowsWithMultipleColumns = 0;
    for (final line in lines.take(30)) {
      if (_splitCsvLine(line, delimiter).length >= 2) {
        rowsWithMultipleColumns++;
      }
    }

    return rowsWithMultipleColumns >= 2;
  }

  String _detectCsvDelimiterFromLines(List<String> lines) {
    const candidates = <String>[';', ',', '\t', '|'];

    var bestDelimiter = ';';
    var bestScore = -1;

    for (final delimiter in candidates) {
      var score = 0;
      for (final line in lines.take(40)) {
        final cells = _splitCsvLine(line, delimiter);
        if (cells.length >= 2) {
          score += cells.length;
        }
      }

      if (score > bestScore) {
        bestScore = score;
        bestDelimiter = delimiter;
      }
    }

    if (bestScore <= 0) {
      return _detectCsvDelimiter(lines.first);
    }

    return bestDelimiter;
  }

  int _findHeaderRowIndex(List<List<String>> rows) {
    var bestIndex = -1;
    var bestScore = 0;

    for (var i = 0; i < rows.length && i < 25; i++) {
      final score = _headerScore(rows[i]);
      if (score > bestScore) {
        bestScore = score;
        bestIndex = i;
      }
    }

    return bestScore >= 2 ? bestIndex : -1;
  }

  int _headerScore(List<String> cells) {
    var score = 0;
    for (final cell in cells) {
      final value = _normalizeHeader(cell);
      if (value.contains('data') || value.contains('date')) {
        score++;
      }
      if (value.contains('historico') ||
          value.contains('descricao') ||
          value.contains('description')) {
        score++;
      }
      if (value.contains('valor') || value.contains('amount')) {
        score++;
      }
      if (value.contains('debito') ||
          value.contains('credito') ||
          value.contains('tipo')) {
        score++;
      }
    }
    return score;
  }

  int _findLikelyDateColumn(List<List<String>> rows) {
    final maxColumns = rows.fold<int>(0, (maxCols, row) {
      return row.length > maxCols ? row.length : maxCols;
    });

    var bestIndex = 0;
    var bestScore = -1;

    for (var col = 0; col < maxColumns; col++) {
      var score = 0;
      for (final row in rows.take(40)) {
        if (_tryParseDate(_cellAt(row, col)) != null) {
          score++;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestIndex = col;
      }
    }

    return bestScore > 0 ? bestIndex : 0;
  }

  int _findLikelyAmountColumn(List<List<String>> rows) {
    final maxColumns = rows.fold<int>(0, (maxCols, row) {
      return row.length > maxCols ? row.length : maxCols;
    });

    var bestIndex = -1;
    var bestScore = -1;

    for (var col = 0; col < maxColumns; col++) {
      var numeric = 0;
      var signed = 0;

      for (final row in rows.take(60)) {
        final cell = _cellAt(row, col);
        if (cell.isEmpty) {
          continue;
        }

        final parsed = _parseLocalizedNumber(cell);
        if (parsed == null || parsed.abs() <= 0) {
          continue;
        }

        numeric++;
        if (cell.contains('-') || cell.contains('+') || parsed < 0) {
          signed++;
        }
      }

      final score = (signed * 3) + numeric;
      if (score > bestScore) {
        bestScore = score;
        bestIndex = col;
      }
    }

    return bestScore > 1 ? bestIndex : -1;
  }

  DateTime? _resolveCsvDate(
    List<String> cells,
    int dateIndex,
    String rawLine,
  ) {
    final indexed = _tryParseDate(_cellAt(cells, dateIndex));
    if (indexed != null) {
      return indexed;
    }

    for (final cell in cells) {
      final parsed = _tryParseDate(cell);
      if (parsed != null) {
        return parsed;
      }
    }

    return _tryParseDate(rawLine);
  }

  String _buildCsvTitle({
    required List<String> cells,
    required int historyIndex,
    required int descriptionIndex,
    required int titleIndex,
    required String fallbackRawLine,
  }) {
    final parts = <String>[];
    _appendIfMeaningful(parts, _cellAt(cells, historyIndex));
    _appendIfMeaningful(parts, _cellAt(cells, descriptionIndex));
    _appendIfMeaningful(parts, _cellAt(cells, titleIndex));

    if (parts.isNotEmpty) {
      return parts.join(' - ').trim();
    }

    return _extractTitle(fallbackRawLine);
  }

  void _appendIfMeaningful(List<String> parts, String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return;
    }

    if (parts.any((item) => item.toLowerCase() == trimmed.toLowerCase())) {
      return;
    }

    parts.add(trimmed);
  }

  bool _isLikelyCsvMetadataRow(List<String> cells) {
    final first = _normalizeHeader(_cellAt(cells, 0));
    if (first.isEmpty) {
      return false;
    }

    if (first.contains('extrato') ||
        first.startsWith('conta') ||
        first.startsWith('periodo') ||
        first.startsWith('saldo')) {
      return true;
    }

    if (cells.length == 2 &&
        (first.startsWith('conta') ||
            first.startsWith('agencia') ||
            first.startsWith('saldo'))) {
      return true;
    }

    return false;
  }

  TransactionType? _parseTypeFromQif(String typeRaw) {
    final normalized = typeRaw.trim().toUpperCase();
    switch (normalized) {
      case 'CREDIT':
      case 'CR':
      case 'DEP':
      case 'DEPOSIT':
      case 'INT':
        return TransactionType.income;
      case 'DEBIT':
      case 'DB':
      case 'PAYMENT':
      case 'WITHDRAWAL':
      case 'ATM':
      case 'CHECK':
        return TransactionType.expense;
      default:
        return _parseTypeFromText(typeRaw);
    }
  }

  String _detectCsvDelimiter(String line) {
    final semicolon = ';'.allMatches(line).length;
    final comma = ','.allMatches(line).length;
    final tab = '\t'.allMatches(line).length;

    if (tab > semicolon && tab > comma) {
      return '\t';
    }
    if (semicolon >= comma) {
      return ';';
    }
    return ',';
  }

  List<String> _splitCsvLine(String line, String delimiter) {
    final cells = <String>[];
    var buffer = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];

      if (char == '"') {
        final nextIsQuote = i + 1 < line.length && line[i + 1] == '"';
        if (inQuotes && nextIsQuote) {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
        continue;
      }

      if (!inQuotes && char == delimiter) {
        cells.add(buffer.toString().trim());
        buffer = StringBuffer();
        continue;
      }

      buffer.write(char);
    }

    cells.add(buffer.toString().trim());
    return cells;
  }

  int _findHeaderIndex(List<String> headerCells, List<String> keywords) {
    final normalized =
        headerCells.map((cell) => _normalizeHeader(cell)).toList();
    for (var i = 0; i < normalized.length; i++) {
      final value = normalized[i];
      for (final keyword in keywords) {
        if (value.contains(keyword)) {
          return i;
        }
      }
    }
    return -1;
  }

  String _normalizeHeader(String value) {
    final withoutAccents = value
        .toLowerCase()
        .replaceAll('\u00E7', 'c')
        .replaceAll('\u00E3', 'a')
        .replaceAll('\u00E1', 'a')
        .replaceAll('\u00E0', 'a')
        .replaceAll('\u00E2', 'a')
        .replaceAll('\u00E9', 'e')
        .replaceAll('\u00EA', 'e')
        .replaceAll('\u00ED', 'i')
        .replaceAll('\u00F3', 'o')
        .replaceAll('\u00F4', 'o')
        .replaceAll('\u00F5', 'o')
        .replaceAll('\u00FA', 'u');
    return withoutAccents.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _cellAt(List<String> cells, int index) {
    if (index < 0 || index >= cells.length) {
      return '';
    }
    return cells[index].trim();
  }

  DateTime? _safeDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) {
      return null;
    }
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final maxDay = DateTime(year, month + 1, 0).day;
    if (day > maxDay) {
      return null;
    }
    return DateTime(year, month, day);
  }

  FinanceCategory _guessCategory(String title, TransactionType? type) {
    final normalized = title.toLowerCase();

    if (type == TransactionType.income) {
      if (normalized.contains('salario') ||
          normalized.contains('provento') ||
          normalized.contains('credito') ||
          normalized.contains('pix recebido')) {
        return FinanceCategory.salary;
      }
      return FinanceCategory.other;
    }

    if (normalized.contains('mercado') ||
        normalized.contains('ifood') ||
        normalized.contains('restaurante') ||
        normalized.contains('padaria') ||
        normalized.contains('supermercado')) {
      return FinanceCategory.food;
    }

    if (normalized.contains('uber') ||
        normalized.contains('99') ||
        normalized.contains('combustivel') ||
        normalized.contains('posto') ||
        normalized.contains('metro') ||
        normalized.contains('onibus')) {
      return FinanceCategory.transport;
    }

    if (normalized.contains('cinema') ||
        normalized.contains('streaming') ||
        normalized.contains('netflix') ||
        normalized.contains('spotify')) {
      return FinanceCategory.leisure;
    }

    if (normalized.contains('farmacia') ||
        normalized.contains('hospital') ||
        normalized.contains('consulta') ||
        normalized.contains('clinica')) {
      return FinanceCategory.health;
    }

    if (normalized.contains('aluguel') ||
        normalized.contains('condominio') ||
        normalized.contains('energia') ||
        normalized.contains('agua') ||
        normalized.contains('internet')) {
      return FinanceCategory.housing;
    }

    if (normalized.contains('curso') ||
        normalized.contains('faculdade') ||
        normalized.contains('escola') ||
        normalized.contains('livro')) {
      return FinanceCategory.education;
    }

    return FinanceCategory.other;
  }

  double _confidence({
    required String title,
    required double? amount,
    required DateTime? date,
  }) {
    var score = 0.2;
    if (title.trim().isNotEmpty) {
      score += 0.3;
    }
    if (amount != null && amount > 0) {
      score += 0.3;
    }
    if (date != null) {
      score += 0.2;
    }
    return min(1, score);
  }
}

class _AmountAndType {
  const _AmountAndType({
    required this.amount,
    required this.type,
  });

  final double? amount;
  final TransactionType? type;

  _AmountAndType copyWith({
    double? amount,
    TransactionType? type,
  }) {
    return _AmountAndType(
      amount: amount ?? this.amount,
      type: type ?? this.type,
    );
  }
}
