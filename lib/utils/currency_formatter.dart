import 'package:intl/intl.dart';

class CurrencyFormatter {
  const CurrencyFormatter._();

  static String format(
    double amount, {
    String currencyCode = 'BRL',
  }) {
    final symbol = _symbolFor(currencyCode);
    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: symbol,
      decimalDigits: 2,
    ).format(amount);
  }

  static String _symbolFor(String currencyCode) {
    switch (currencyCode) {
      case 'USD':
        return r'$';
      case 'EUR':
        return 'EUR';
      case 'BRL':
      default:
        return 'R\$';
    }
  }
}
