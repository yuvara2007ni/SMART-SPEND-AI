import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/budget_provider.dart';
import '../../widgets/empty_state_widget.dart';

/// Displays logged 80% / 100% budget alerts for the selected month.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final budgetProvider = context.watch<BudgetProvider>();
    final alerts = budgetProvider.alerts;

    return Scaffold(
      appBar: AppBar(title: const Text('Budget alerts')),
      body: alerts.isEmpty
          ? const EmptyStateWidget(
              icon: Icons.notifications_none_rounded,
              title: 'No alerts this month',
              message:
                  'Alerts appear here when spending reaches 80% or 100% of a budget.',
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: alerts.length,
              itemBuilder: (ctx, i) {
                final alert = alerts[i];
                final color = alert.level >= 100
                    ? AppColors.expense
                    : AppColors.warning;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Icon(
                      alert.level >= 100
                          ? Icons.error_outline_rounded
                          : Icons.warning_amber_rounded,
                      color: color,
                    ),
                    title: Text(
                      alert.level >= 100
                          ? 'Budget limit reached'
                          : 'Budget warning (${alert.level}%)',
                    ),
                    subtitle: Text(alert.message),
                    trailing: alert.isRead
                        ? null
                        : TextButton(
                            onPressed: alert.id == null
                                ? null
                                : () => budgetProvider.markAlertRead(alert.id!),
                            child: const Text('Mark read'),
                          ),
                  ),
                );
              },
            ),
    );
  }
}
