import 'package:equatable/equatable.dart';

import 'transaction.dart';

class Budget extends Equatable {
  const Budget({
    required this.category,
    required this.limit,
  });

  final FinanceCategory category;
  final double limit;

  Budget copyWith({
    FinanceCategory? category,
    double? limit,
  }) {
    return Budget(
      category: category ?? this.category,
      limit: limit ?? this.limit,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'category': category.name,
      'limitValue': limit,
    };
  }

  factory Budget.fromMap(Map<String, dynamic> map) {
    return Budget(
      category: FinanceCategory.values.firstWhere(
        (value) => value.name == map['category'],
        orElse: () => FinanceCategory.other,
      ),
      limit: (map['limitValue'] as num).toDouble(),
    );
  }

  @override
  List<Object?> get props => [category, limit];
}
