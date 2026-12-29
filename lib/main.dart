import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/utils/date_utils_ext.dart';
import 'data/database/database_helper.dart';
import 'features/alerts/notification_service.dart';
import 'providers/advisor_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/transaction_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await DatabaseHelper.instance.database;
  await NotificationService.instance.init();

  final monthKey = AppDateUtils.currentMonthKey();
  final settingsProvider = SettingsProvider();
  final txnProvider = TransactionProvider();
  final budgetProvider = BudgetProvider();
  final advisorProvider = AdvisorProvider();

  await Future.wait([
    settingsProvider.load(),
    txnProvider.loadAll(),
    budgetProvider.loadMonth(monthKey),
    advisorProvider.evaluateMonth(monthKey),
  ]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settingsProvider),
        ChangeNotifierProvider.value(value: txnProvider),
        ChangeNotifierProvider.value(value: budgetProvider),
        ChangeNotifierProvider.value(value: advisorProvider),
      ],
      child: const SmartSpendApp(),
    ),
  );
}
