import 'dart:convert';

import 'package:crypto/crypto.dart';

class StatementHashService {
  const StatementHashService();

  String buildHash({
    required DateTime date,
    required double amount,
    required String title,
    required String type,
    String? sourceRef,
  }) {
    final normalizedTitle =
        title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final payload = <String, dynamic>{
      'date': DateTime(date.year, date.month, date.day).toIso8601String(),
      'amount': amount.toStringAsFixed(2),
      'title': normalizedTitle,
      'type': type,
      'sourceRef': sourceRef ?? '',
    };
    final bytes = utf8.encode(jsonEncode(payload));
    return sha256.convert(bytes).toString();
  }
}
