import 'transaction.dart';

class RecurringRule {
  const RecurringRule({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.intervalType,
    required this.startDate,
    required this.nextRunAt,
    required this.createdAt,
    required this.updatedAt,
    this.endDate,
    this.dayOfMonth,
    this.active = true,
    this.source = 'manual',
  });

  final String id;
  final String title;
  final double amount;
  final TransactionType type;
  final FinanceCategory category;
  final RecurrenceInterval intervalType;
  final DateTime startDate;
  final DateTime? endDate;
  final int? dayOfMonth;
  final bool active;
  final DateTime nextRunAt;
  final String source;
  final DateTime createdAt;
  final DateTime updatedAt;

  RecurringRule copyWith({
    String? id,
    String? title,
    double? amount,
    TransactionType? type,
    FinanceCategory? category,
    RecurrenceInterval? intervalType,
    DateTime? startDate,
    DateTime? endDate,
    int? dayOfMonth,
    bool? active,
    DateTime? nextRunAt,
    String? source,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RecurringRule(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      category: category ?? this.category,
      intervalType: intervalType ?? this.intervalType,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      active: active ?? this.active,
      nextRunAt: nextRunAt ?? this.nextRunAt,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'type': type.name,
      'category': category.name,
      'intervalType': intervalType.name,
      'startDate': startDate.millisecondsSinceEpoch,
      'endDate': endDate?.millisecondsSinceEpoch,
      'dayOfMonth': dayOfMonth,
      'active': active ? 1 : 0,
      'nextRunAt': nextRunAt.millisecondsSinceEpoch,
      'source': source,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory RecurringRule.fromMap(Map<String, dynamic> map) {
    final typeName = (map['type'] as String?) ?? TransactionType.expense.name;
    final categoryName =
        (map['category'] as String?) ?? FinanceCategory.other.name;
    final intervalName =
        (map['intervalType'] as String?) ?? RecurrenceInterval.monthly.name;

    return RecurringRule(
      id: map['id'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as num).toDouble(),
      type: TransactionType.values.firstWhere(
        (value) => value.name == typeName,
        orElse: () => TransactionType.expense,
      ),
      category: FinanceCategory.values.firstWhere(
        (value) => value.name == categoryName,
        orElse: () => FinanceCategory.other,
      ),
      intervalType: RecurrenceInterval.values.firstWhere(
        (value) => value.name == intervalName,
        orElse: () => RecurrenceInterval.monthly,
      ),
      startDate: DateTime.fromMillisecondsSinceEpoch(map['startDate'] as int),
      endDate: map['endDate'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(map['endDate'] as int),
      dayOfMonth: map['dayOfMonth'] as int?,
      active: (map['active'] as int? ?? 0) == 1,
      nextRunAt: DateTime.fromMillisecondsSinceEpoch(map['nextRunAt'] as int),
      source: (map['source'] as String?) ?? 'manual',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }
}
