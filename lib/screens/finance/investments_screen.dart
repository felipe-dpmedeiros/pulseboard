import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/investment.dart';
import '../../providers/finance_provider.dart';
import '../../providers/investment_provider.dart';
import '../../utils/currency_formatter.dart';

class InvestmentsScreen extends StatelessWidget {
  const InvestmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InvestmentProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Investimentos'),
        actions: [
          IconButton(
            onPressed: provider.loading
                ? null
                : () => context.read<InvestmentProvider>().refreshQuotes(),
            tooltip: 'Atualizar cotacoes',
            icon: const Icon(Icons.refresh_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddContributionSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Novo aporte'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          _SummaryCard(
            invested: provider.totalInvested,
            marketValue: provider.totalMarketValue,
            pnl: provider.totalPnL,
          ),
          const SizedBox(height: 12),
          if (provider.assets.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nenhum investimento cadastrado ainda.'),
              ),
            )
          else
            for (final asset in provider.assets) _AssetTile(asset: asset),
        ],
      ),
    );
  }

  Future<void> _openAddContributionSheet(BuildContext context) async {
    final tickerController = TextEditingController();
    final nameController = TextEditingController();
    final qtyController = TextEditingController();
    final priceController = TextEditingController();
    var type = InvestmentType.stock;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        final bottomInset = MediaQuery.of(context).viewInsets.bottom;

        return StatefulBuilder(
          builder: (context, setState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Novo aporte manual',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tickerController,
                      decoration: const InputDecoration(
                        labelText: 'Ticker (ex: PETR4)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome do ativo',
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<InvestmentType>(
                      value: type,
                      items: InvestmentType.values
                          .map(
                            (item) => DropdownMenuItem<InvestmentType>(
                              value: item,
                              child: Text(item.name.toUpperCase()),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => type = value);
                      },
                      decoration: const InputDecoration(labelText: 'Tipo'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: qtyController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Quantidade'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: priceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Preco medio por cota'),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () async {
                          final ticker = tickerController.text.trim();
                          final name = nameController.text.trim();
                          final qty = double.tryParse(
                              qtyController.text.replaceAll(',', '.'));
                          final price = double.tryParse(
                              priceController.text.replaceAll(',', '.'));

                          if (ticker.isEmpty ||
                              qty == null ||
                              qty <= 0 ||
                              price == null ||
                              price <= 0) {
                            return;
                          }

                          final investmentProvider =
                              context.read<InvestmentProvider>();
                          final financeProvider =
                              context.read<FinanceProvider>();

                          await investmentProvider.addContribution(
                            ticker: ticker,
                            name: name,
                            type: type,
                            quantity: qty,
                            price: price,
                          );

                          await financeProvider.addInvestmentContribution(
                            ticker: ticker,
                            amount: qty * price,
                          );

                          await investmentProvider.refreshQuotes();

                          if (context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                        child: const Text('Salvar aporte'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.invested,
    required this.marketValue,
    required this.pnl,
  });

  final double invested;
  final double marketValue;
  final double pnl;

  @override
  Widget build(BuildContext context) {
    final pnlPositive = pnl >= 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Carteira', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text('Total investido: ${CurrencyFormatter.format(invested)}'),
            Text('Valor de mercado: ${CurrencyFormatter.format(marketValue)}'),
            Text(
              'Resultado: ${CurrencyFormatter.format(pnl)}',
              style: TextStyle(
                color: pnlPositive
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetTile extends StatelessWidget {
  const _AssetTile({required this.asset});

  final InvestmentAsset asset;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InvestmentProvider>();
    final quote = provider.quotes[asset.ticker.toUpperCase()];
    final currentPrice = quote?.price ?? asset.averagePrice;
    final marketValue = currentPrice * asset.quantity;
    final invested = asset.averagePrice * asset.quantity;
    final pnl = marketValue - invested;

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          child: Text(
            asset.ticker.length <= 2
                ? asset.ticker
                : asset.ticker.substring(0, 2),
          ),
        ),
        title: Text('${asset.ticker} • ${asset.name}'),
        subtitle: Text(
          'Qtd: ${asset.quantity.toStringAsFixed(4)} | PM: ${CurrencyFormatter.format(asset.averagePrice)}\n'
          'Cotacao: ${CurrencyFormatter.format(currentPrice)}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(CurrencyFormatter.format(marketValue)),
            Text(
              CurrencyFormatter.format(pnl),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: pnl >= 0
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }
}
