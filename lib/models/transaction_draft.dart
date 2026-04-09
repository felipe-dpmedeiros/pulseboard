import 'transaction.dart';

class TransactionDraft {
  const TransactionDraft({
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.date,
    this.isRecurring = false,
    this.recurrenceInterval = RecurrenceInterval.none,
    this.installmentTotal = 1,
    this.rawDescription,
    this.sourceType = TransactionSourceType.manual,
    this.sourceRef,
    this.confidenceScore,
  });

  final String title;
  final double amount;
  final TransactionType type;
  final FinanceCategory category;
  final DateTime date;
  final bool isRecurring;
  final RecurrenceInterval recurrenceInterval;
  final int installmentTotal;
  final String? rawDescription;
  final TransactionSourceType sourceType;
  final String? sourceRef;
  final double? confidenceScore;

  bool get hasInstallments => installmentTotal > 1;
}
