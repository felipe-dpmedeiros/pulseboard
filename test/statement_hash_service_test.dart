import 'package:flutter_test/flutter_test.dart';
import 'package:pulseboard/services/statement/statement_hash_service.dart';

void main() {
  const service = StatementHashService();

  group('StatementHashService', () {
    test('normalizes repeated whitespace in title before hashing', () {
      final baseDate = DateTime(2026, 4, 5);

      final hashWithSingleSpace = service.buildHash(
        date: baseDate,
        amount: 42.35,
        title: 'Mercado Central',
        type: 'expense',
        sourceRef: 'batch-1',
      );

      final hashWithManySpaces = service.buildHash(
        date: baseDate,
        amount: 42.35,
        title: 'Mercado   Central',
        type: 'expense',
        sourceRef: 'batch-1',
      );

      expect(hashWithManySpaces, equals(hashWithSingleSpace));
    });

    test('keeps hash stable for case and edge spaces', () {
      final baseDate = DateTime(2026, 4, 5);

      final canonical = service.buildHash(
        date: baseDate,
        amount: 10,
        title: 'Padaria da Esquina',
        type: 'expense',
      );

      final variant = service.buildHash(
        date: baseDate,
        amount: 10,
        title: '  PADARIA   DA    ESQUINA  ',
        type: 'expense',
      );

      expect(variant, equals(canonical));
    });
  });
}
