import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils_ext.dart';
import '../../core/utils/money_utils.dart';
import '../../providers/advisor_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/empty_state_widget.dart';
import '../../widgets/transaction_tile.dart';
import '../transactions/add_edit_transaction_screen.dart';

/// Home dashboard showing overall balance, monthly totals, budget progress,
/// and the five most recent transactions.
class DashboardScreen extends StatelessWidget {
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenBudget;
  final VoidCallback? onOpenAdvisor;
  final VoidCallback? onOpenAlerts;
  final VoidCallback? onOpenSettings;

  const DashboardScreen({
    super.key,
    this.onOpenHistory,
    this.onOpenBudget,
    this.onOpenAdvisor,
    this.onOpenAlerts,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final txnProvider = context.watch<TransactionProvider>();
    final budgetProvider = context.watch<BudgetProvider>();
    final advisorProvider = context.watch<AdvisorProvider>();
    final topTip = advisorProvider.topTip;
    final unreadAlerts = budgetProvider.alerts.where((a) => !a.isRead).length;
    final monthKey = AppDateUtils.currentMonthKey();
    final monthLabel = AppDateUtils.formatDisplayMonth(monthKey);
    final totals = txnProvider.currentMonthTotals;
    final overallBudget = budgetProvider.overallBudget;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Spend AI'),
        actions: [
          if (onOpenAlerts != null)
            IconButton(
              tooltip: 'Budget alerts',
              onPressed: onOpenAlerts,
              icon: Badge(
                isLabelVisible: unreadAlerts > 0,
                label: Text('$unreadAlerts'),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
          if (onOpenSettings != null)
            IconButton(
              tooltip: 'Settings',
              onPressed: onOpenSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await txnProvider.loadAll();
          await budgetProvider.loadMonth(monthKey);
          await advisorProvider.evaluateMonth(monthKey);
        },
        child: txnProvider.isLoading && txnProvider.categories.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  if (txnProvider.error != null) ...[
                    Card(
                      color: AppColors.expenseContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline,
                                color: AppColors.expense),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                txnProvider.error!,
                                style: const TextStyle(
                                  color: AppColors.onExpenseContainer,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: txnProvider.loadAll,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Balance summary card
                  Card(
                    color: scheme.primary,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current balance',
                            style: textTheme.bodyMedium?.copyWith(
                              color: scheme.onPrimary.withValues(alpha: 0.85),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            MoneyUtils.formatPaise(txnProvider.balancePaise),
                            style: textTheme.displaySmall?.copyWith(
                              color: scheme.onPrimary,
                              fontSize: 32,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: _SummaryChip(
                                  icon: Icons.arrow_downward_rounded,
                                  label: 'Income ($monthLabel)',
                                  amount: MoneyUtils.formatPaise(
                                    totals.incomePaise,
                                  ),
                                  onPrimary: scheme.onPrimary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _SummaryChip(
                                  icon: Icons.arrow_upward_rounded,
                                  label: 'Expenses',
                                  amount: MoneyUtils.formatPaise(
                                    totals.expensePaise,
                                  ),
                                  onPrimary: scheme.onPrimary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Monthly budget card
                  Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: onOpenBudget,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: overallBudget == null
                            ? Row(
                                children: [
                                  Icon(Icons.track_changes_rounded,
                                      color: scheme.primary),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('No monthly budget set',
                                            style: textTheme.titleMedium),
                                        Text(
                                          'Set a limit for $monthLabel to track alerts.',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded),
                                ],
                              )
                            : _BudgetProgressBody(
                                monthLabel: monthLabel,
                                spentPaise:
                                    budgetProvider.spentForBudget(overallBudget),
                                limitPaise: overallBudget.limitPaise,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Advisor shortcut card
                  Card(
                    color: scheme.surfaceContainerLow,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: onOpenAdvisor,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(Icons.lightbulb_outline_rounded,
                                color: scheme.primary),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    topTip?.title ?? 'Smart Advisor',
                                    style: textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    topTip?.message ??
                                        'Open Smart Advisor for explainable spending tips based on your numbers.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Recent transactions header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Recent transactions', style: textTheme.titleLarge),
                      if (onOpenHistory != null)
                        TextButton(
                          onPressed: onOpenHistory,
                          child: const Text('See all'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (txnProvider.recentTransactions.isEmpty)
                    EmptyStateWidget(
                      icon: Icons.receipt_long_outlined,
                      title: 'No transactions yet',
                      message:
                          'Tap Add to record your first expense or income.',
                      actionLabel: 'Add transaction',
                      onAction: () => _openAddScreen(context),
                    )
                  else
                    ...txnProvider.recentTransactions.map(
                      (t) => TransactionTile(
                        transaction: t,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                AddEditTransactionScreen(existing: t),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  void _openAddScreen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AddEditTransactionScreen(),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String amount;
  final Color onPrimary;

  const _SummaryChip({
    required this.icon,
    required this.label,
    required this.amount,
    required this.onPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: onPrimary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: onPrimary),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: onPrimary.withValues(alpha: 0.9),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            amount,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: onPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetProgressBody extends StatelessWidget {
  final String monthLabel;
  final int spentPaise;
  final int limitPaise;

  const _BudgetProgressBody({
    required this.monthLabel,
    required this.spentPaise,
    required this.limitPaise,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final remaining = limitPaise - spentPaise;
    final pct = limitPaise > 0 ? (spentPaise / limitPaise) * 100 : 0.0;
    final progress = (pct / 100).clamp(0.0, 1.0);
    final barColor = pct >= 100
        ? AppColors.expense
        : (pct >= 80 ? AppColors.warning : scheme.primary);
    final statusText = pct >= 100
        ? 'Budget exceeded (${pct.toStringAsFixed(0)}%)'
        : (pct >= 80
            ? 'Near limit (${pct.toStringAsFixed(0)}%)'
            : '${pct.toStringAsFixed(0)}% used');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('$monthLabel budget', style: textTheme.titleMedium),
            Text(
              statusText,
              style: textTheme.labelMedium?.copyWith(color: barColor),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            color: barColor,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Spent ${MoneyUtils.formatPaise(spentPaise)} of ${MoneyUtils.formatPaise(limitPaise)}',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            Text(
              remaining >= 0
                  ? '${MoneyUtils.formatPaise(remaining)} left'
                  : 'Over ${MoneyUtils.formatPaise(remaining.abs())}',
              style: textTheme.labelMedium?.copyWith(
                color: remaining >= 0 ? scheme.onSurface : AppColors.expense,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
