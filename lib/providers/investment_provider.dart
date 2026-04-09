import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../database/investment_dao.dart';
import '../models/investment.dart';
import '../services/investments/quote_service.dart';

class InvestmentProvider extends ChangeNotifier {
  InvestmentProvider({
    InvestmentDao? investmentDao,
    QuoteService? quoteService,
    Uuid? uuid,
  })  : _investmentDao = investmentDao ?? const InvestmentDao(),
        _quoteService = quoteService ?? QuoteService(),
        _uuid = uuid ?? const Uuid();

  final InvestmentDao _investmentDao;
  final QuoteService _quoteService;
  final Uuid _uuid;

  bool _loading = false;
  List<InvestmentAsset> _assets = <InvestmentAsset>[];
  Map<String, InvestmentQuote> _quotes = <String, InvestmentQuote>{};
  double _totalInvested = 0;
  double _totalMarketValue = 0;
  double _totalPnL = 0;

  bool get loading => _loading;
  List<InvestmentAsset> get assets => List.unmodifiable(_assets);
  Map<String, InvestmentQuote> get quotes => Map.unmodifiable(_quotes);

  Future<void> loadData() async {
    _loading = true;
    notifyListeners();

    try {
      _assets = await _investmentDao.getAllAssets();
      _quotes = await _investmentDao
          .getQuotesByTickers(_assets.map((item) => item.ticker));
      _recomputeAggregates();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> addOrUpdateAsset({
    String? id,
    required String ticker,
    required String name,
    required InvestmentType type,
    required double quantity,
    required double averagePrice,
    String currency = 'BRL',
  }) async {
    final now = DateTime.now();
    DateTime createdAt = now;
    if (id != null) {
      final existingIndex = _assets.indexWhere((a) => a.id == id);
      if (existingIndex != -1) {
        createdAt = _assets[existingIndex].createdAt;
      }
    }

    final asset = InvestmentAsset(
      id: id ?? _uuid.v4(),
      ticker: ticker.trim().toUpperCase(),
      name: name.trim().isEmpty ? ticker.trim().toUpperCase() : name.trim(),
      type: type,
      quantity: quantity,
      averagePrice: averagePrice,
      currency: currency,
      createdAt: createdAt,
      updatedAt: now,
    );

    await _investmentDao.upsertAsset(asset);

    final index = _assets.indexWhere((item) => item.id == asset.id);
    if (index == -1) {
      _assets = [asset, ..._assets];
    } else {
      _assets[index] = asset;
    }

    _recomputeAggregates();

    notifyListeners();
  }

  Future<void> addContribution({
    required String ticker,
    required String name,
    required InvestmentType type,
    required double quantity,
    required double price,
    String currency = 'BRL',
  }) async {
    final normalized = ticker.trim().toUpperCase();
    InvestmentAsset? existing;
    for (final item in _assets) {
      if (item.ticker == normalized) {
        existing = item;
        break;
      }
    }

    if (existing == null) {
      await addOrUpdateAsset(
        ticker: normalized,
        name: name,
        type: type,
        quantity: quantity,
        averagePrice: price,
        currency: currency,
      );
      return;
    }

    final current = existing;
    final totalQty = current.quantity + quantity;
    final totalInvested =
        (current.quantity * current.averagePrice) + (quantity * price);

    await addOrUpdateAsset(
      id: current.id,
      ticker: current.ticker,
      name: current.name,
      type: current.type,
      quantity: totalQty,
      averagePrice: totalQty <= 0 ? 0 : totalInvested / totalQty,
      currency: current.currency,
    );
  }

  Future<void> deleteAsset(String id) async {
    await _investmentDao.deleteAsset(id);
    _assets.removeWhere((item) => item.id == id);
    _recomputeAggregates();
    notifyListeners();
  }

  Future<void> refreshQuotes() async {
    final tickers = _assets.map((item) => item.ticker).toSet();
    if (tickers.isEmpty) {
      return;
    }

    _loading = true;
    notifyListeners();

    try {
      final fetchedQuotes = await Future.wait(
        tickers.map((ticker) => _quoteService.fetchQuote(ticker)),
      );

      for (final quote in fetchedQuotes) {
        if (quote == null) {
          continue;
        }
        await _investmentDao.upsertQuote(quote);
        _quotes[quote.ticker.toUpperCase()] = quote;
      }

      _recomputeAggregates();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  double get totalInvested => _totalInvested;
  double get totalMarketValue => _totalMarketValue;
  double get totalPnL => _totalPnL;

  void _recomputeAggregates() {
    var invested = 0.0;
    var market = 0.0;

    for (final asset in _assets) {
      invested += asset.quantity * asset.averagePrice;
      final quote = _quotes[asset.ticker.toUpperCase()];
      final price = quote?.price ?? asset.averagePrice;
      market += asset.quantity * price;
    }

    _totalInvested = invested;
    _totalMarketValue = market;
    _totalPnL = market - invested;
  }
}
