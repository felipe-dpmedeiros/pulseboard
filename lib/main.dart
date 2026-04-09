import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/dashboard_provider.dart';
import 'providers/finance_provider.dart';
import 'providers/finance_chat_provider.dart';
import 'providers/investment_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/statement_import_provider.dart';
import 'providers/task_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    await FlutterDownloader.initialize(
      debug: kDebugMode,
      ignoreSsl: false,
    );
  }

  await initializeDateFormatting('pt_BR');

  final settingsProvider = SettingsProvider();
  await settingsProvider.load();

  final taskProvider = TaskProvider();
  final financeProvider = FinanceProvider();
  final investmentProvider = InvestmentProvider();
  final statementImportProvider = StatementImportProvider();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
        ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
        ChangeNotifierProvider<FinanceProvider>.value(value: financeProvider),
        ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider),
        ChangeNotifierProvider<StatementImportProvider>.value(
          value: statementImportProvider,
        ),
        ChangeNotifierProxyProvider3<TaskProvider, FinanceProvider,
            InvestmentProvider, DashboardProvider>(
          create: (_) => DashboardProvider()
            ..bind(taskProvider, financeProvider, investmentProvider),
          update: (_, task, finance, investment, dashboard) {
            final provider = dashboard ?? DashboardProvider();
            provider.bind(task, finance, investment);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider3<FinanceProvider, InvestmentProvider,
            SettingsProvider, FinanceChatProvider>(
          create: (_) => FinanceChatProvider(),
          update: (_, finance, investment, settings, chat) {
            final provider = chat ?? FinanceChatProvider();
            provider.bind(finance, investment, settings);
            return provider;
          },
        ),
      ],
      child: const PulseBoardApp(),
    ),
  );

  // Warm up local data after first frame so startup feels faster.
  unawaited(
    _warmUpData(
      taskProvider: taskProvider,
      financeProvider: financeProvider,
      investmentProvider: investmentProvider,
      statementImportProvider: statementImportProvider,
    ),
  );
}

Future<void> _warmUpData({
  required TaskProvider taskProvider,
  required FinanceProvider financeProvider,
  required InvestmentProvider investmentProvider,
  required StatementImportProvider statementImportProvider,
}) async {
  await taskProvider.loadTasks();
  await financeProvider.loadData();
  await investmentProvider.loadData();
  await statementImportProvider.loadRecentBatches();
}
