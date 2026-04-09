import 'package:equatable/equatable.dart';

enum TransactionType { income, expense }

enum TransactionSourceType {
  manual,
  statementImport,
  aiChat,
  toolCall,
  recurringGenerator,
  investment,
}

enum RecurrenceInterval {
  none,
  weekly,
  monthly,
  yearly,
}

enum FinanceCategory {
  food,
  transport,
  leisure,
  health,
  housing,
  education,
  salary,
  other,
}

class Transaction extends Equatable {
  const Transaction({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.date,
    required this.createdAt,
    this.sourceType = TransactionSourceType.manual,
    this.sourceRef,
    this.confidenceScore,
    this.rawDescription,
    this.isRecurring = false,
    this.recurrenceInterval = RecurrenceInterval.none,
    this.recurrenceGroupId,
    this.installmentIndex,
    this.installmentTotal,
    this.parentTransactionId,
    this.isInvestment = false,
    this.investmentAssetId,
    this.externalHash,
  });

  final String id;
  final String title;
  final double amount;
  final TransactionType type;
  final FinanceCategory category;
  final DateTime date;
  final DateTime createdAt;
  final TransactionSourceType sourceType;
  final String? sourceRef;
  final double? confidenceScore;
  final String? rawDescription;
  final bool isRecurring;
  final RecurrenceInterval recurrenceInterval;
  final String? recurrenceGroupId;
  final int? installmentIndex;
  final int? installmentTotal;
  final String? parentTransactionId;
  final bool isInvestment;
  final String? investmentAssetId;
  final String? externalHash;

  Transaction copyWith({
    String? id,
    String? title,
    double? amount,
    TransactionType? type,
    FinanceCategory? category,
    DateTime? date,
    DateTime? createdAt,
    TransactionSourceType? sourceType,
    String? sourceRef,
    double? confidenceScore,
    String? rawDescription,
    bool? isRecurring,
    RecurrenceInterval? recurrenceInterval,
    String? recurrenceGroupId,
    int? installmentIndex,
    int? installmentTotal,
    String? parentTransactionId,
    bool? isInvestment,
    String? investmentAssetId,
    String? externalHash,
  }) {
    return Transaction(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      category: category ?? this.category,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      sourceType: sourceType ?? this.sourceType,
      sourceRef: sourceRef ?? this.sourceRef,
      confidenceScore: confidenceScore ?? this.confidenceScore,
      rawDescription: rawDescription ?? this.rawDescription,
      isRecurring: isRecurring ?? this.isRecurring,
      recurrenceInterval: recurrenceInterval ?? this.recurrenceInterval,
      recurrenceGroupId: recurrenceGroupId ?? this.recurrenceGroupId,
      installmentIndex: installmentIndex ?? this.installmentIndex,
      installmentTotal: installmentTotal ?? this.installmentTotal,
      parentTransactionId: parentTransactionId ?? this.parentTransactionId,
      isInvestment: isInvestment ?? this.isInvestment,
      investmentAssetId: investmentAssetId ?? this.investmentAssetId,
      externalHash: externalHash ?? this.externalHash,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'type': type.name,
      'category': category.name,
      'date': date.millisecondsSinceEpoch,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'sourceType': sourceType.name,
      'sourceRef': sourceRef,
      'confidenceScore': confidenceScore,
      'rawDescription': rawDescription,
      'isRecurring': isRecurring ? 1 : 0,
      'recurrenceInterval': recurrenceInterval.name,
      'recurrenceGroupId': recurrenceGroupId,
      'installmentIndex': installmentIndex,
      'installmentTotal': installmentTotal,
      'parentTransactionId': parentTransactionId,
      'isInvestment': isInvestment ? 1 : 0,
      'investmentAssetId': investmentAssetId,
      'externalHash': externalHash,
    };
  }

  factory Transaction.fromMap(Map<String, dynamic> map) {
    final sourceTypeName = (map['sourceType'] as String?) ?? 'manual';
    final recurrenceName = (map['recurrenceInterval'] as String?) ?? 'none';

    return Transaction(
      id: map['id'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as num).toDouble(),
      type: TransactionType.values.firstWhere(
        (value) => value.name == map['type'],
        orElse: () => TransactionType.expense,
      ),
      category: FinanceCategory.values.firstWhere(
        (value) => value.name == map['category'],
        orElse: () => FinanceCategory.other,
      ),
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      sourceType: TransactionSourceType.values.firstWhere(
        (value) => value.name == sourceTypeName,
        orElse: () => TransactionSourceType.manual,
      ),
      sourceRef: map['sourceRef'] as String?,
      confidenceScore: (map['confidenceScore'] as num?)?.toDouble(),
      rawDescription: map['rawDescription'] as String?,
      isRecurring: (map['isRecurring'] as int? ?? 0) == 1,
      recurrenceInterval: RecurrenceInterval.values.firstWhere(
        (value) => value.name == recurrenceName,
        orElse: () => RecurrenceInterval.none,
      ),
      recurrenceGroupId: map['recurrenceGroupId'] as String?,
      installmentIndex: map['installmentIndex'] as int?,
      installmentTotal: map['installmentTotal'] as int?,
      parentTransactionId: map['parentTransactionId'] as String?,
      isInvestment: (map['isInvestment'] as int? ?? 0) == 1,
      investmentAssetId: map['investmentAssetId'] as String?,
      externalHash: map['externalHash'] as String?,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        amount,
        type,
        category,
        date,
        createdAt,
        sourceType,
        sourceRef,
        confidenceScore,
        rawDescription,
        isRecurring,
        recurrenceInterval,
        recurrenceGroupId,
        installmentIndex,
        installmentTotal,
        parentTransactionId,
        isInvestment,
        investmentAssetId,
        externalHash,
      ];
}

class MonthlySummary extends Equatable {
  const MonthlySummary({
    required this.month,
    required this.income,
    required this.expense,
  });

  final DateTime month;
  final double income;
  final double expense;

  @override
  List<Object?> get props => [month, income, expense];
}
