import 'package:equatable/equatable.dart';

import 'transaction.dart';

enum StatementSourceFormat {
  pastedText,
  csv,
  ofx,
  qif,
  pdfOcr,
}

enum ImportBatchStatus {
  pending,
  reviewed,
  completed,
  failed,
}

class StatementImportBatch extends Equatable {
  const StatementImportBatch({
    required this.id,
    required this.createdAt,
    required this.sourceFormat,
    required this.rawInput,
    required this.parsedCount,
    required this.confirmedCount,
    required this.status,
  });

  final String id;
  final DateTime createdAt;
  final StatementSourceFormat sourceFormat;
  final String rawInput;
  final int parsedCount;
  final int confirmedCount;
  final ImportBatchStatus status;

  StatementImportBatch copyWith({
    String? id,
    DateTime? createdAt,
    StatementSourceFormat? sourceFormat,
    String? rawInput,
    int? parsedCount,
    int? confirmedCount,
    ImportBatchStatus? status,
  }) {
    return StatementImportBatch(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      sourceFormat: sourceFormat ?? this.sourceFormat,
      rawInput: rawInput ?? this.rawInput,
      parsedCount: parsedCount ?? this.parsedCount,
      confirmedCount: confirmedCount ?? this.confirmedCount,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'sourceFormat': sourceFormat.name,
      'rawInput': rawInput,
      'parsedCount': parsedCount,
      'confirmedCount': confirmedCount,
      'status': status.name,
    };
  }

  factory StatementImportBatch.fromMap(Map<String, dynamic> map) {
    return StatementImportBatch(
      id: map['id'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      sourceFormat: StatementSourceFormat.values.firstWhere(
        (value) => value.name == map['sourceFormat'],
        orElse: () => StatementSourceFormat.pastedText,
      ),
      rawInput: map['rawInput'] as String,
      parsedCount: map['parsedCount'] as int? ?? 0,
      confirmedCount: map['confirmedCount'] as int? ?? 0,
      status: ImportBatchStatus.values.firstWhere(
        (value) => value.name == map['status'],
        orElse: () => ImportBatchStatus.pending,
      ),
    );
  }

  @override
  List<Object?> get props => [
        id,
        createdAt,
        sourceFormat,
        rawInput,
        parsedCount,
        confirmedCount,
        status,
      ];
}

class StatementImportItem extends Equatable {
  const StatementImportItem({
    required this.id,
    required this.batchId,
    required this.lineRaw,
    this.title,
    this.amount,
    this.type,
    this.category,
    this.date,
    this.confidence,
    this.approved = false,
    this.createdTransactionId,
    this.errorMessage,
  });

  final String id;
  final String batchId;
  final String lineRaw;
  final String? title;
  final double? amount;
  final TransactionType? type;
  final FinanceCategory? category;
  final DateTime? date;
  final double? confidence;
  final bool approved;
  final String? createdTransactionId;
  final String? errorMessage;

  bool get isValid =>
      (title?.trim().isNotEmpty ?? false) &&
      amount != null &&
      amount! > 0 &&
      type != null &&
      date != null;

  StatementImportItem copyWith({
    String? id,
    String? batchId,
    String? lineRaw,
    String? title,
    double? amount,
    TransactionType? type,
    FinanceCategory? category,
    DateTime? date,
    double? confidence,
    bool? approved,
    String? createdTransactionId,
    String? errorMessage,
  }) {
    return StatementImportItem(
      id: id ?? this.id,
      batchId: batchId ?? this.batchId,
      lineRaw: lineRaw ?? this.lineRaw,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      category: category ?? this.category,
      date: date ?? this.date,
      confidence: confidence ?? this.confidence,
      approved: approved ?? this.approved,
      createdTransactionId: createdTransactionId ?? this.createdTransactionId,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'batchId': batchId,
      'lineRaw': lineRaw,
      'title': title,
      'amount': amount,
      'type': type?.name,
      'category': category?.name,
      'date': date?.millisecondsSinceEpoch,
      'confidence': confidence,
      'approved': approved ? 1 : 0,
      'createdTransactionId': createdTransactionId,
      'errorMessage': errorMessage,
    };
  }

  factory StatementImportItem.fromMap(Map<String, dynamic> map) {
    TransactionType? parseType(String? value) {
      if (value == null) {
        return null;
      }
      for (final item in TransactionType.values) {
        if (item.name == value) {
          return item;
        }
      }
      return null;
    }

    FinanceCategory? parseCategory(String? value) {
      if (value == null) {
        return null;
      }
      for (final item in FinanceCategory.values) {
        if (item.name == value) {
          return item;
        }
      }
      return null;
    }

    return StatementImportItem(
      id: map['id'] as String,
      batchId: map['batchId'] as String,
      lineRaw: map['lineRaw'] as String,
      title: map['title'] as String?,
      amount: (map['amount'] as num?)?.toDouble(),
      type: parseType(map['type'] as String?),
      category: parseCategory(map['category'] as String?),
      date: map['date'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      confidence: (map['confidence'] as num?)?.toDouble(),
      approved: (map['approved'] as int? ?? 0) == 1,
      createdTransactionId: map['createdTransactionId'] as String?,
      errorMessage: map['errorMessage'] as String?,
    );
  }

  @override
  List<Object?> get props => [
        id,
        batchId,
        lineRaw,
        title,
        amount,
        type,
        category,
        date,
        confidence,
        approved,
        createdTransactionId,
        errorMessage,
      ];
}
