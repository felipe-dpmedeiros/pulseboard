import 'package:equatable/equatable.dart';

enum InvestmentType {
  stock,
  fii,
  etf,
  crypto,
  bond,
  other,
}

class InvestmentAsset extends Equatable {
  const InvestmentAsset({
    required this.id,
    required this.ticker,
    required this.name,
    required this.type,
    required this.quantity,
    required this.averagePrice,
    required this.currency,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String ticker;
  final String name;
  final InvestmentType type;
  final double quantity;
  final double averagePrice;
  final String currency;
  final DateTime createdAt;
  final DateTime updatedAt;

  double get investedValue => quantity * averagePrice;

  InvestmentAsset copyWith({
    String? id,
    String? ticker,
    String? name,
    InvestmentType? type,
    double? quantity,
    double? averagePrice,
    String? currency,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return InvestmentAsset(
      id: id ?? this.id,
      ticker: ticker ?? this.ticker,
      name: name ?? this.name,
      type: type ?? this.type,
      quantity: quantity ?? this.quantity,
      averagePrice: averagePrice ?? this.averagePrice,
      currency: currency ?? this.currency,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ticker': ticker,
      'name': name,
      'type': type.name,
      'quantity': quantity,
      'averagePrice': averagePrice,
      'currency': currency,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory InvestmentAsset.fromMap(Map<String, dynamic> map) {
    return InvestmentAsset(
      id: map['id'] as String,
      ticker: map['ticker'] as String,
      name: map['name'] as String,
      type: InvestmentType.values.firstWhere(
        (value) => value.name == map['type'],
        orElse: () => InvestmentType.other,
      ),
      quantity: (map['quantity'] as num).toDouble(),
      averagePrice: (map['averagePrice'] as num).toDouble(),
      currency: map['currency'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }

  @override
  List<Object?> get props => [
        id,
        ticker,
        name,
        type,
        quantity,
        averagePrice,
        currency,
        createdAt,
        updatedAt,
      ];
}

class InvestmentQuote extends Equatable {
  const InvestmentQuote({
    required this.ticker,
    required this.price,
    required this.currency,
    required this.fetchedAt,
    required this.source,
  });

  final String ticker;
  final double price;
  final String currency;
  final DateTime fetchedAt;
  final String source;

  Map<String, dynamic> toMap() {
    return {
      'ticker': ticker,
      'price': price,
      'currency': currency,
      'fetchedAt': fetchedAt.millisecondsSinceEpoch,
      'source': source,
    };
  }

  factory InvestmentQuote.fromMap(Map<String, dynamic> map) {
    return InvestmentQuote(
      ticker: map['ticker'] as String,
      price: (map['price'] as num).toDouble(),
      currency: map['currency'] as String,
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(map['fetchedAt'] as int),
      source: map['source'] as String,
    );
  }

  @override
  List<Object?> get props => [ticker, price, currency, fetchedAt, source];
}
