import 'package:flutter/material.dart';

class AppSettings {
  static const String officialGoogleGemma3nUrl =
      'https://huggingface.co/google/gemma-3n-E2B-it-litert-lm/resolve/main/gemma-3n-E2B-it-int4.litertlm?download=true';
  static const String publicGemma3nUrl =
      'https://huggingface.co/bhrum108/gemma-3n-E2B-it-litertlm/resolve/main/gemma-3n-E2B-it-int4.litertlm?download=true';

  const AppSettings({
    required this.themeMode,
    required this.seedColor,
    required this.useDynamicColor,
    required this.currencyCode,
    required this.closingDay,
    required this.salaryDay,
    required this.expenseDay,
    required this.taskReminders,
    required this.budgetAlerts,
    required this.onboardingCompleted,
    required this.aiFeaturesEnabled,
    required this.aiModelPath,
    required this.aiModelDownloadUrl,
    required this.appLockEnabled,
    required this.appPinHash,
  });

  final ThemeMode themeMode;
  final Color seedColor;
  final bool useDynamicColor;
  final String currencyCode;
  final int closingDay;
  final int salaryDay;
  final int expenseDay;
  final bool taskReminders;
  final bool budgetAlerts;
  final bool onboardingCompleted;
  final bool aiFeaturesEnabled;
  final String aiModelPath;
  final String aiModelDownloadUrl;
  final bool appLockEnabled;
  final String appPinHash;

  factory AppSettings.defaults() {
    return const AppSettings(
      themeMode: ThemeMode.system,
      seedColor: Color(0xFF4285F4),
      useDynamicColor: true,
      currencyCode: 'BRL',
      closingDay: 30,
      salaryDay: 5,
      expenseDay: 10,
      taskReminders: true,
      budgetAlerts: true,
      onboardingCompleted: false,
      aiFeaturesEnabled: false,
      aiModelPath: '',
      aiModelDownloadUrl: publicGemma3nUrl,
      appLockEnabled: false,
      appPinHash: '',
    );
  }

  AppSettings copyWith({
    ThemeMode? themeMode,
    Color? seedColor,
    bool? useDynamicColor,
    String? currencyCode,
    int? closingDay,
    int? salaryDay,
    int? expenseDay,
    bool? taskReminders,
    bool? budgetAlerts,
    bool? onboardingCompleted,
    bool? aiFeaturesEnabled,
    String? aiModelPath,
    String? aiModelDownloadUrl,
    bool? appLockEnabled,
    String? appPinHash,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      seedColor: seedColor ?? this.seedColor,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      currencyCode: currencyCode ?? this.currencyCode,
      closingDay: closingDay ?? this.closingDay,
      salaryDay: salaryDay ?? this.salaryDay,
      expenseDay: expenseDay ?? this.expenseDay,
      taskReminders: taskReminders ?? this.taskReminders,
      budgetAlerts: budgetAlerts ?? this.budgetAlerts,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      aiFeaturesEnabled: aiFeaturesEnabled ?? this.aiFeaturesEnabled,
      aiModelPath: aiModelPath ?? this.aiModelPath,
      aiModelDownloadUrl: aiModelDownloadUrl ?? this.aiModelDownloadUrl,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      appPinHash: appPinHash ?? this.appPinHash,
    );
  }
}
