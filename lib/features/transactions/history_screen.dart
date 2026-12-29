import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/date_utils_ext.dart';
import '../../data/models/transaction_model.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/empty_state_widget.dart';
import '../../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';

/// Searchable, filterable transaction history grouped by date (newest first).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange(TransactionProvider provider) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (range != null) {
      await provider.applyFilters(
        startDate: AppDateUtils.toIsoDate(range.start),
        endDate: AppDateUtils.toIsoDate(range.end),
        replaceDates: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TransactionProvider>();
    final items = provider.filteredTransactions;
    final grouped = <String, List<TransactionModel>>{};
    for (final t in items) {
      grouped.putIfAbsent(t.date, () => []).add(t);
    }
    final dateKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (provider.hasActiveFilters)
            TextButton(
              onPressed: () {
                _searchController.clear();
                provider.clearFilters();
              },
              child: const Text('Clear all'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search note or category',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          provider.applyFilters(search: '');
                        },
                      )
                    : null,
              ),
              onChanged: (value) => provider.applyFilters(search: value),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: provider.filterType == null,
                  onSelected: (_) => provider.applyFilters(
                    type: null,
                    replaceType: true,
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Expense'),
                  selected: provider.filterType == 'expense',
                  onSelected: (_) => provider.applyFilters(
                    type: provider.filterType == 'expense' ? null : 'expense',
                    replaceType: true,
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Income'),
                  selected: provider.filterType == 'income',
                  onSelected: (_) => provider.applyFilters(
                    type: provider.filterType == 'income' ? null : 'income',
                    replaceType: true,
                  ),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.date_range_rounded, size: 18),
                  label: Text(
                    provider.filterStartDate == null
                        ? 'Date range'
                        : '${AppDateUtils.formatShortDate(provider.filterStartDate!)} - ${AppDateUtils.formatShortDate(provider.filterEndDate!)}',
                  ),
                  onPressed: () => _pickDateRange(provider),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (provider.categories.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: provider.categories.map((cat) {
                  final selected = provider.filterCategoryId == cat.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(cat.name),
                      selected: selected,
                      onSelected: (_) => provider.applyFilters(
                        categoryId: selected ? null : cat.id,
                        replaceCategory: true,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: items.isEmpty
                ? EmptyStateWidget(
                    icon: Icons.search_off_rounded,
                    title: provider.hasActiveFilters
                        ? 'No matching transactions'
                        : 'No transactions yet',
                    message: provider.hasActiveFilters
                        ? 'Try changing or clearing your active filters.'
                        : 'Tap Add to record your first income or expense.',
                    actionLabel:
                        provider.hasActiveFilters ? 'Clear filters' : null,
                    onAction: provider.hasActiveFilters
                        ? () {
                            _searchController.clear();
                            provider.clearFilters();
                          }
                        : null,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: dateKeys.length,
                    itemBuilder: (ctx, index) {
                      final key = dateKeys[index];
                      final dayItems = grouped[key]!;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              AppDateUtils.formatDisplayDate(key),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ),
                          ...dayItems.map(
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
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
