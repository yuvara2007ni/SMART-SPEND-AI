import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils_ext.dart';
import '../../core/utils/money_utils.dart';
import '../../data/models/category_model.dart';
import '../../data/repositories/transaction_repository.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/empty_state_widget.dart';

/// Daily, Weekly (Mon–Sun), and Monthly reports with fl_chart pie & bar charts.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final TransactionRepository _txnRepo = TransactionRepository();

  String _mode = 'monthly'; // 'daily', 'weekly', 'monthly'
  DateTime _anchorDate = DateTime.now();
  bool _loading = true;
  TotalsSummary _totals =
      const TotalsSummary(incomePaise: 0, expensePaise: 0);
  Map<int, int> _byCategory = {};
  Map<String, int> _dailyExpenses = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _periodLabel() {
    if (_mode == 'daily') {
      return AppDateUtils.formatDisplayDate(AppDateUtils.toIsoDate(_anchorDate));
    }
    if (_mode == 'weekly') {
      final start = AppDateUtils.startOfWeek(_anchorDate);
      final end = AppDateUtils.endOfWeek(_anchorDate);
      return '${AppDateUtils.formatShortDate(AppDateUtils.toIsoDate(start))} – ${AppDateUtils.formatShortDate(AppDateUtils.toIsoDate(end))}';
    }
    return AppDateUtils.formatDisplayMonth(AppDateUtils.toMonthKey(_anchorDate));
  }

  (String, String) _rangeKeys() {
    if (_mode == 'daily') {
      final key = AppDateUtils.toIsoDate(_anchorDate);
      return (key, key);
    }
    if (_mode == 'weekly') {
      return (
        AppDateUtils.toIsoDate(AppDateUtils.startOfWeek(_anchorDate)),
        AppDateUtils.toIsoDate(AppDateUtils.endOfWeek(_anchorDate)),
      );
    }
    final monthKey = AppDateUtils.toMonthKey(_anchorDate);
    return (
      AppDateUtils.firstDayOfMonth(monthKey),
      AppDateUtils.lastDayOfMonth(monthKey),
    );
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final (start, end) = _rangeKeys();
    final totals = await _txnRepo.getTotalsForRange(start, end);
    final byCat = await _txnRepo.getCategoryExpensesForRange(start, end);
    final daily = await _txnRepo.getDailyExpensesForRange(start, end);
    if (!mounted) return;
    setState(() {
      _totals = totals;
      _byCategory = byCat;
      _dailyExpenses = daily;
      _loading = false;
    });
  }

  void _shiftPeriod(int direction) {
    setState(() {
      if (_mode == 'daily') {
        _anchorDate = _anchorDate.add(Duration(days: direction));
      } else if (_mode == 'weekly') {
        _anchorDate = _anchorDate.add(Duration(days: 7 * direction));
      } else {
        _anchorDate = DateTime(_anchorDate.year, _anchorDate.month + direction, 1);
      }
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<TransactionProvider>().categories;
    final catMap = <int, CategoryModel>{
      for (final c in categories)
        if (c.id != null) c.id!: c,
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'daily', label: Text('Daily')),
              ButtonSegment(value: 'weekly', label: Text('Weekly')),
              ButtonSegment(value: 'monthly', label: Text('Monthly')),
            ],
            selected: {_mode},
            onSelectionChanged: (sel) {
              setState(() => _mode = sel.first);
              _load();
            },
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Previous period',
                onPressed: () => _shiftPeriod(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  _periodLabel(),
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: 'Next period',
                onPressed: () => _shiftPeriod(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Income',
                  value: MoneyUtils.formatPaise(_totals.incomePaise),
                  color: AppColors.income,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricTile(
                  label: 'Expenses',
                  value: MoneyUtils.formatPaise(_totals.expensePaise),
                  color: AppColors.expense,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricTile(
                  label: 'Net',
                  value: MoneyUtils.formatPaise(_totals.netPaise),
                  color: _totals.netPaise >= 0
                      ? AppColors.income
                      : AppColors.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_totals.expensePaise == 0 && _totals.incomePaise == 0)
            const EmptyStateWidget(
              icon: Icons.bar_chart_rounded,
              title: 'No data for this period',
              message: 'Add transactions or switch to an earlier period to see charts.',
            )
          else ...[
            if (_byCategory.isNotEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Category breakdown',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 200,
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 42,
                            sections: _buildPieSections(catMap),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._buildLegend(catMap),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (_dailyExpenses.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Spending over time',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 200,
                        child: BarChart(_buildBarData()),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<PieChartSectionData> _buildPieSections(Map<int, CategoryModel> catMap) {
    final entries = _byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = _totals.expensePaise;

    return List.generate(entries.length, (i) {
      final entry = entries[i];
      final pct = total > 0 ? (entry.value / total) * 100.0 : 0.0;
      final color = AppColors.chartPalette[i % AppColors.chartPalette.length];
      return PieChartSectionData(
        value: entry.value.toDouble(),
        color: color,
        radius: 56,
        title: pct >= 8 ? '${pct.toStringAsFixed(0)}%' : '',
        titleStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      );
    });
  }

  List<Widget> _buildLegend(Map<int, CategoryModel> catMap) {
    final entries = _byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = _totals.expensePaise;

    return List.generate(entries.length, (i) {
      final entry = entries[i];
      final name = catMap[entry.key]?.name ?? 'Other';
      final pct = total > 0 ? (entry.value / total) * 100.0 : 0.0;
      final color = AppColors.chartPalette[i % AppColors.chartPalette.length];
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(name)),
            Text(
              '${MoneyUtils.formatPaise(entry.value)} (${pct.toStringAsFixed(0)}%)',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    });
  }

  BarChartData _buildBarData() {
    final entries = _dailyExpenses.entries.toList();
    final maxVal = entries
        .map((e) => e.value / 100.0)
        .fold<double>(0, (prev, el) => el > prev ? el : prev);

    return BarChartData(
      maxY: maxVal == 0 ? 100 : maxVal * 1.2,
      gridData: const FlGridData(show: true, drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: (val, _) {
              final idx = val.toInt();
              if (idx < 0 || idx >= entries.length) return const SizedBox();
              final dateKey = entries[idx].key;
              final day = dateKey.substring(8, 10);
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(day, style: const TextStyle(fontSize: 10)),
              );
            },
          ),
        ),
      ),
      barGroups: List.generate(entries.length, (i) {
        return BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: entries[i].value / 100.0,
              color: Theme.of(context).colorScheme.primary,
              width: entries.length > 10 ? 8 : 18,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        );
      }),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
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
