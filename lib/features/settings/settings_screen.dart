import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils_ext.dart';
import '../../core/validators/app_validators.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/category_model.dart';
import '../../providers/advisor_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../alerts/notification_service.dart';

/// Theme mode, notification toggle, custom category management, and two-step reset.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final txnProvider = context.watch<TransactionProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Light'),
                    icon: Icon(Icons.light_mode_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Dark'),
                    icon: Icon(Icons.dark_mode_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('System'),
                    icon: Icon(Icons.settings_brightness_outlined),
                  ),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (sel) => settings.setThemeMode(sel.first),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Notifications', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: SwitchListTile(
              title: const Text('Budget threshold notifications'),
              subtitle:
                  const Text('Notify once when spending hits 80% or 100%'),
              value: settings.notificationsEnabled,
              onChanged: (enabled) async {
                if (enabled) {
                  await NotificationService.instance
                      .requestPermissionIfNeeded();
                }
                await settings.setNotificationsEnabled(enabled);
              },
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Categories',
                  style: Theme.of(context).textTheme.titleMedium),
              TextButton.icon(
                onPressed: () => _showAddCategoryDialog(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add'),
              ),
            ],
          ),
          Card(
            child: Column(
              children: txnProvider.categories.map((cat) {
                return ListTile(
                  title: Text(cat.name),
                  subtitle: Text(cat.type),
                  trailing: IconButton(
                    tooltip: 'Delete category',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () async {
                      if (cat.id == null) return;
                      final err = await txnProvider.deleteCategory(cat.id!);
                      if (err != null && context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
          Text('Data & privacy',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: Icon(Icons.delete_forever_rounded,
                  color: Theme.of(context).colorScheme.error),
              title: const Text('Erase all data'),
              subtitle: const Text('Two-step confirmation. Keeps default categories.'),
              onTap: () => _confirmAndResetAll(context),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: const ListTile(
              leading: Icon(Icons.info_outline_rounded),
              title: Text(AppConstants.appName),
              subtitle: Text(
                'Version 1.0.0 • Offline Android app • All data stays on your device.',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddCategoryDialog(BuildContext context) async {
    final nameController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String type = 'expense';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add category'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'expense', label: Text('Expense')),
                    ButtonSegment(value: 'income', label: Text('Income')),
                  ],
                  selected: {type},
                  onSelectionChanged: (s) => setState(() => type = s.first),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: nameController,
                  decoration:
                      const InputDecoration(labelText: 'Category name'),
                  validator: AppValidators.validateCategoryName,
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
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && context.mounted) {
      final err = await context.read<TransactionProvider>().addCategory(
            CategoryModel(
              name: nameController.text.trim(),
              type: type,
              icon: 'category',
              color: 0xFF0F766E,
              isDefault: false,
            ),
          );
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err)));
      }
    }
    nameController.dispose();
  }

  Future<void> _confirmAndResetAll(BuildContext context) async {
    final step1 = await showConfirmDialog(
      context,
      title: 'Erase all data? (Step 1 of 2)',
      message: 'This deletes every transaction, budget, alert, and custom category.',
      confirmLabel: 'Continue',
    );
    if (!step1 || !context.mounted) return;

    final step2 = await showConfirmDialog(
      context,
      title: 'Are you absolutely sure? (Step 2 of 2)',
      message: 'This action cannot be undone.',
      confirmLabel: 'Erase everything',
    );
    if (!step2 || !context.mounted) return;

    await DatabaseHelper.instance.resetAllData();
    if (!context.mounted) return;
    final monthKey = AppDateUtils.currentMonthKey();
    await context.read<TransactionProvider>().loadAll();
    await context.read<BudgetProvider>().loadMonth(monthKey);
    await context.read<AdvisorProvider>().evaluateMonth(monthKey);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All data erased. Default categories restored.')),
      );
    }
  }
}
