import 'package:flutter_test/flutter_test.dart';
import 'package:pulseboard/models/statement_import.dart';
import 'package:pulseboard/models/transaction.dart';
import 'package:pulseboard/services/statement/statement_parser_service.dart';

void main() {
  final parser = StatementParserService();

  group('StatementParserService CSV', () {
    test('parses CSV with pre-header metadata lines', () async {
      const csv = '''
Extrato Conta Corrente
Conta ;171151240
Periodo ;05/03/2026 a 05/04/2026
Saldo ;14.653,88

Data Lan\u00E7amento;Hist\u00F3rico;Descri\u00E7\u00E3o;Valor;Saldo
04/04/2026;Pix enviado ;Adriana Claudia Della Paschoa;-148,50;14.653,88
30/03/2026;Pix enviado ;Adriana Claudia Della Paschoa;-2.000,00;14.802,38
29/03/2026;Pix enviado ;Adriana Claudia Della Paschoa;-375,00;16.802,38
24/03/2026;Pix enviado ;Uber Do Brasil Tecnologia Ltda;-18,98;17.177,38
22/03/2026;Pix enviado ;Maira Dos Santos Barcelos;-70,00;17.196,36
22/03/2026;Pix enviado ;Uber Do Brasil Tecnologia Ltda;-30,99;17.266,36
22/03/2026;Pix enviado ;Felipe Della Paschoa De Medeiros;-50,00;17.297,35
13/03/2026;Cr\u00E9dito Evento B3;* Prov * Rendimento 323                Mxrf11;32,30;17.347,35
13/03/2026;Compra no debito;Taco Bell              Sao Paulo     Bra;-5,00;17.315,05
12/03/2026;Pix recebido devolvido;Vin\u00EDcius Toffoli Pereira;-364,00;17.320,05
09/03/2026;Pagamento efetuado;Pagamento Fatura - FELIPE DELLA PASCHOA DE MEDEIROS;-752,89;17.684,05
06/03/2026;Pix enviado ;Natanael Souza Oliveira;-44,00;18.436,94
''';

      final parsed = await parser.parse(
        batchId: 'batch-csv',
        rawInput: csv,
        format: StatementSourceFormat.csv,
      );

      final validItems =
          parsed.where((item) => item.isValid).toList(growable: false);
      expect(validItems.length, 12);

      final first = validItems.first;
      expect(first.date, DateTime(2026, 4, 4));
      expect(first.amount, closeTo(148.50, 0.001));
      expect(first.type, TransactionType.expense);
      expect(first.title, contains('Adriana Claudia Della Paschoa'));

      final credit = validItems.firstWhere(
        (item) => (item.title ?? '').toLowerCase().contains('evento b3'),
      );
      expect(credit.amount, closeTo(32.30, 0.001));
      expect(credit.type, TransactionType.income);
    });

    test('detects CSV structure even when imported as pasted text', () async {
      const input = '''
Extrato Conta Corrente
Conta ;171151240
Data Lan\u00E7amento;Hist\u00F3rico;Descri\u00E7\u00E3o;Valor;Saldo
04/04/2026;Pix enviado ;Adriana;-148,50;14.653,88
''';

      final parsed = await parser.parse(
        batchId: 'batch-smart-text',
        rawInput: input,
        format: StatementSourceFormat.pastedText,
      );

      final validItems =
          parsed.where((item) => item.isValid).toList(growable: false);
      expect(validItems.length, 1);
      expect(validItems.first.type, TransactionType.expense);
      expect(validItems.first.amount, closeTo(148.50, 0.001));
    });
  });

  group('StatementParserService QIF', () {
    test('parses QIF bank transactions', () async {
      const qif = '''
!Type:Bank
D04/04/2026
T-148,50
PPix enviado
MAdriana Claudia Della Paschoa
^
D13/03/2026
T32,30
PCredito Evento B3
MProvento MXRF11
^
''';

      final parsed = await parser.parse(
        batchId: 'batch-qif',
        rawInput: qif,
        format: StatementSourceFormat.qif,
      );

      final validItems =
          parsed.where((item) => item.isValid).toList(growable: false);
      expect(validItems.length, 2);
      expect(validItems[0].type, TransactionType.expense);
      expect(validItems[0].amount, closeTo(148.50, 0.001));
      expect(validItems[1].type, TransactionType.income);
      expect(validItems[1].amount, closeTo(32.30, 0.001));
    });
  });
}
