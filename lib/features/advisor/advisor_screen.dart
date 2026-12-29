import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils_ext.dart';
import '../../data/models/advisor_tip.dart';
import '../../providers/advisor_provider.dart';

/// Displays explainable, rule-based Smart Advisor cards ordered by priority.
class AdvisorScreen extends StatelessWidget {
  const AdvisorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdvisorProvider>();
    final monthKey = AppDateUtils.currentMonthKey();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Advisor'),
        actions: [
          IconButton(
            tooltip: 'Refresh advice',
            onPressed: () => provider.evaluateMonth(monthKey),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.evaluateMonth(monthKey),
        child: provider.isLoading && provider.tips.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  Text(
                    'Rule-based suggestions for ${AppDateUtils.formatDisplayMonth(monthKey)} — every tip shows the exact numbers behind it.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 16),
                  ...provider.tips.map((tip) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _AdvisorTipCard(tip: tip),
                      )),
                ],
              ),
      ),
    );
  }
}

class _AdvisorTipCard extends StatelessWidget {
  final AdvisorTip tip;

  const _AdvisorTipCard({required this.tip});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (accent, icon, label) = switch (tip.severity) {
      'danger' => (AppColors.expense, Icons.warning_amber_rounded, 'Urgent'),
      'warning' => (AppColors.warning, Icons.trending_up_rounded, 'Watch'),
      'positive' => (
          AppColors.income,
          Icons.check_circle_outline_rounded,
          'On track'
        ),
      _ => (scheme.primary, Icons.info_outline_rounded, 'Info'),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tip.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(tip.message, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                tip.figuresUsed,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
