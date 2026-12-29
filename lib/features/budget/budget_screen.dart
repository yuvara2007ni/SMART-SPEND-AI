import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils_ext.dart';
import '../../core/utils/money_utils.dart';
import '../../core/validators/app_validators.dart';
import '../../data/models/budget_model.dart';
import '../../data/models/category_model.dart';
import '../../providers/advisor_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state_widget.dart';

/// Manage monthly overall budget and optional per-category expense budgets.
class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final budgetProvider = context.watch<BudgetProvider>();
    final txnProvider = context.watch<TransactionProvider>();
    final monthKey = budgetProvider.selectedMonth;
    final monthLabel = AppDateUtils.formatDisplayMonth(monthKey);
    final overall = budgetProvider.overallBudget;
    final categoryBudgets = budgetProvider.categoryBudgets;
    final expenseCategories = txnProvider.categoriesByType('expense');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budgets'),
        actions: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: () {
              final prev = AppDateUtils.previousMonthKey(monthKey);
              budgetProvider.loadMonth(prev);
            },
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                monthLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Current month',
            onPressed: () {
              budgetProvider.loadMonth(AppDateUtils.currentMonthKey());
            },
            icon: const Icon(Icons.today_rounded),
          ),
        ],
      ),
      body: budgetProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Text('Overall monthly budget',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (overall == null)
                  EmptyStateWidget(
                    icon: Icons.track_changes_rounded,
                    title: 'No overall budget for $monthLabel',
                    message:
                        'Set a monthly limit to track progress and get 80% / 100% alerts.',
                    actionLabel: 'Set overall budget',
                    onAction: () => _showBudgetDialog(
                      context,
                      monthKey: monthKey,
                      title: 'Overall budget ($monthLabel)',
                    ),
                  )
                else
                  _BudgetCard(
                    title: 'Overall budget',
                    budget: overall,
                    spentPaise: budgetProvider.spentForBudget(overall),
                    onEdit: () => _showBudgetDialog(
                      context,
                      monthKey: monthKey,
                      title: 'Edit overall budget',
                      existing: overall,
                    ),
                    onDelete: () => _deleteBudget(context, overall),
                  ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Category budgets',
                        style: Theme.of(context).textTheme.titleLarge),
                    TextButton.icon(
                      onPressed: () => _showCategoryBudgetDialog(
                        context,
                        monthKey: monthKey,
                        expenseCategories: expenseCategories,
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (categoryBudgets.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Optional: set spending limits for specific categories like Food or Travel.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ),
                  )
                else
                  ...categoryBudgets.map(
                    (b) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _BudgetCard(
                        title: b.categoryName ?? 'Category',
                        budget: b,
                        spentPaise: budgetProvider.spentForBudget(b),
                        onEdit: () => _showBudgetDialog(
                          context,
                          monthKey: monthKey,
                          title: 'Edit ${b.categoryName ?? "category"} budget',
                          categoryId: b.categoryId,
                          existing: b,
                        ),
                        onDelete: () => _deleteBudget(context, b),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _deleteBudget(BuildContext context, BudgetModel budget) async {
    if (budget.id == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Remove budget?',
      message: 'This will remove the limit for this month.',
      confirmLabel: 'Remove',
    );
    if (!ok || !context.mounted) return;
    await context.read<BudgetProvider>().deleteBudget(budget.id!);
    if (context.mounted) {
      await context
          .read<AdvisorProvider>()
          .evaluateMonth(AppDateUtils.currentMonthKey());
    }
  }

  Future<void> _showBudgetDialog(
    BuildContext context, {
    required String monthKey,
    required String title,
    int? categoryId,
    BudgetModel? existing,
  }) async {
    final controller = TextEditingController(
      text: existing != null
          ? MoneyUtils.paiseToInputString(existing.limitPaise)
          : '',
    );
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Monthly limit (₹)',
              prefixText: '₹ ',
            ),
            validator: AppValidators.validateAmount,
            autofocus: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      final paise = MoneyUtils.parseRupeesToPaise(controller.text);
      if (paise != null) {
        final bp = context.read<BudgetProvider>();
        await bp.saveBudget(
          monthKey: monthKey,
          categoryId: categoryId ?? existing?.categoryId,
          limitPaise: paise,
        );
        await bp.checkAndRecordNewAlerts(monthKey);
        if (context.mounted) {
          await context
              .read<AdvisorProvider>()
              .evaluateMonth(AppDateUtils.currentMonthKey());
        }
      }
    }
    controller.dispose();
  }

  Future<void> _showCategoryBudgetDialog(
    BuildContext context, {
    required String monthKey,
    required List<CategoryModel> expenseCategories,
  }) async {
    int? selectedCatId =
        expenseCategories.isNotEmpty ? expenseCategories.first.id : null;
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add category budget'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: selectedCatId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: expenseCategories
                      .map(
                        (c) => DropdownMenuItem<int>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setState(() => selectedCatId = val),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: controller,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Monthly limit (₹)',
                    prefixText: '₹ ',
                  ),
                  validator: AppValidators.validateAmount,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
              onPressed: () {
                if ((formKey.currentState?.validate() ?? false) &&
                    selectedCatId != null) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && context.mounted && selectedCatId != null) {
      final paise = MoneyUtils.parseRupeesToPaise(controller.text);
      if (paise != null) {
        final bp = context.read<BudgetProvider>();
        await bp.saveBudget(
          monthKey: monthKey,
          categoryId: selectedCatId,
          limitPaise: paise,
        );
        await bp.checkAndRecordNewAlerts(monthKey);
      }
    }
    controller.dispose();
  }
}

class _BudgetCard extends StatelessWidget {
  final String title;
  final BudgetModel budget;
  final int spentPaise;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _BudgetCard({
    required this.title,
    required this.budget,
    required this.spentPaise,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final pct = budget.limitPaise > 0
        ? (spentPaise / budget.limitPaise) * 100.0
        : 0.0;
    final remaining = budget.limitPaise - spentPaise;
    final barColor = pct >= 100
        ? AppColors.expense
        : (pct >= 80 ? AppColors.warning : scheme.primary);
    final badge = pct >= 100
        ? 'Reached 100%'
        : (pct >= 80 ? 'Near limit (80%+)' : '${pct.toStringAsFixed(0)}% used');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: textTheme.titleMedium)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: barColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge,
                    style: textTheme.labelSmall?.copyWith(color: barColor),
                  ),
                ),
                IconButton(
                  tooltip: 'Edit',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                IconButton(
                  tooltip: 'Remove',
                  onPressed: onDelete,
                  icon: Icon(Icons.delete_outline,
                      size: 20, color: scheme.error),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0.0, 1.0),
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
                  'Spent ${MoneyUtils.formatPaise(spentPaise)} of ${MoneyUtils.formatPaise(budget.limitPaise)}',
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
        ),
      ),
    );
  }
}
