import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/investment.dart';

class QuoteService {
  QuoteService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  static const Duration _requestTimeout = Duration(seconds: 12);

  final http.Client _httpClient;

  Future<InvestmentQuote?> fetchQuote(String ticker) async {
    final normalized = ticker.trim().toUpperCase();
    if (normalized.isEmpty) {
      return null;
    }

    final candidates = <String>{
      normalized,
      if (!normalized.contains('.')) '$normalized.SA',
    }.toList(growable: false);

    final uri = Uri.parse(
      'https://query1.finance.yahoo.com/v7/finance/quote?symbols=${candidates.join(',')}',
    );

    http.Response response;
    try {
      response = await _httpClient.get(uri).timeout(_requestTimeout);
    } on TimeoutException {
      return null;
    } catch (_) {
      return null;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      return null;
    }

    if (decoded is! Map<String, dynamic>) {
      return null;
    }

    final json = decoded;
    final quoteResponse = json['quoteResponse'] as Map<String, dynamic>?;
    final results = quoteResponse?['result'] as List<dynamic>? ?? const [];

    for (final item in results) {
      if (item is! Map<String, dynamic>) {
        continue;
      }

      final row = item;
      final price = (row['regularMarketPrice'] as num?)?.toDouble();
      final symbol = row['symbol'] as String?;
      if (price == null || price <= 0 || symbol == null) {
        continue;
      }
      final currency = (row['currency'] as String?) ?? 'BRL';

      return InvestmentQuote(
        ticker: symbol.replaceAll('.SA', '').toUpperCase(),
        price: price,
        currency: currency,
        fetchedAt: DateTime.now(),
        source: 'yahoo_finance',
      );
    }

    return null;
  }
}
