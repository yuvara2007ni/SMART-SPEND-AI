import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/category_icon_helper.dart';
import '../../core/utils/date_utils_ext.dart';
import '../../core/utils/money_utils.dart';
import '../../core/validators/app_validators.dart';
import '../../data/models/transaction_model.dart';
import '../../providers/advisor_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../alerts/notification_service.dart';

/// Form screen to add a new transaction or edit/delete an existing one.
class AddEditTransactionScreen extends StatefulWidget {
  final TransactionModel? existing;
  final String initialType;

  const AddEditTransactionScreen({
    super.key,
    this.existing,
    this.initialType = 'expense',
  });

  @override
  State<AddEditTransactionScreen> createState() =>
      _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState extends State<AddEditTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late String _type;
  int? _categoryId;
  late DateTime _selectedDate;
  String? _categoryError;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _type = existing.type;
      _categoryId = existing.categoryId;
      _selectedDate = AppDateUtils.parseIsoDate(existing.date);
      _amountController.text = MoneyUtils.paiseToInputString(existing.amountPaise);
      _noteController.text = existing.note;
    } else {
      _type = widget.initialType;
      _selectedDate = DateTime.now();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(now) ? now : _selectedDate,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final formValid = _formKey.currentState?.validate() ?? false;
    final catErr = AppValidators.validateCategory(_categoryId);
    final dateErr = AppValidators.validateDate(_selectedDate);

    setState(() => _categoryError = catErr);
    if (!formValid || catErr != null || dateErr != null) {
      if (dateErr != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(dateErr)),
        );
      }
      return;
    }

    final amountPaise = MoneyUtils.parseRupeesToPaise(_amountController.text);
    if (amountPaise == null) return;

    setState(() => _isSaving = true);
    final nowIso = DateTime.now().toIso8601String();
    final dateKey = AppDateUtils.toIsoDate(_selectedDate);
    final txn = TransactionModel(
      id: widget.existing?.id,
      type: _type,
      amountPaise: amountPaise,
      categoryId: _categoryId!,
      date: dateKey,
      note: _noteController.text.trim(),
      createdAt: widget.existing?.createdAt ?? nowIso,
      updatedAt: nowIso,
    );

    final txnProvider = context.read<TransactionProvider>();
    final budgetProvider = context.read<BudgetProvider>();
    final ok = await txnProvider.saveTransaction(txn);

    if (!mounted) return;
    if (!ok) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(txnProvider.error ?? 'Could not save transaction.'),
        ),
      );
      return;
    }

    final monthKey = AppDateUtils.toMonthKey(_selectedDate);
    final advisorProvider = context.read<AdvisorProvider>();
    final settingsProvider = context.read<SettingsProvider>();
    await budgetProvider.loadMonth(budgetProvider.selectedMonth);
    await advisorProvider.evaluateMonth(AppDateUtils.currentMonthKey());
    final newAlerts = await budgetProvider.checkAndRecordNewAlerts(monthKey);

    if (newAlerts.isNotEmpty && settingsProvider.notificationsEnabled) {
      for (final alert in newAlerts) {
        await NotificationService.instance.showBudgetAlert(
          id: DateTime.now().millisecondsSinceEpoch % 100000,
          title: alert.level >= 100
              ? 'Budget limit reached'
              : 'Budget warning (${alert.level}%)',
          body: alert.message,
        );
      }
    }

    if (!mounted) return;
    if (newAlerts.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(newAlerts.last.message)),
      );
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing?.id == null || _isSaving) return;

    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete transaction?',
      message: 'This will remove the record and recalculate all totals.',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSaving = true);
    final txnProvider = context.read<TransactionProvider>();
    final budgetProvider = context.read<BudgetProvider>();
    final ok = await txnProvider.deleteTransaction(existing!.id!);

    if (!mounted) return;
    if (ok) {
      final advisorProvider = context.read<AdvisorProvider>();
      await budgetProvider.loadMonth(budgetProvider.selectedMonth);
      await advisorProvider.evaluateMonth(AppDateUtils.currentMonthKey());
      if (mounted) Navigator.of(context).pop(true);
    } else {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(txnProvider.error ?? 'Could not delete transaction.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final txnProvider = context.watch<TransactionProvider>();
    final categories = txnProvider.categoriesByType(_type);

    if (_categoryId != null && !categories.any((c) => c.id == _categoryId)) {
      _categoryId = null;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit transaction' : 'Add transaction'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete transaction',
              onPressed: _isSaving ? null : _delete,
              icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'expense',
                    label: Text('Expense'),
                    icon: Icon(Icons.arrow_upward_rounded),
                  ),
                  ButtonSegment(
                    value: 'income',
                    label: Text('Income'),
                    icon: Icon(Icons.arrow_downward_rounded),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (selection) {
                  setState(() {
                    _type = selection.first;
                    _categoryId = null;
                    _categoryError = null;
                  });
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount (₹)',
                  prefixText: '₹ ',
                  hintText: '0.00',
                ),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                validator: AppValidators.validateAmount,
                autofocus: !_isEditing,
              ),
              const SizedBox(height: 20),
              Text('Category', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) {
                  final selected = cat.id == _categoryId;
                  return ChoiceChip(
                    selected: selected,
                    label: Text(cat.name),
                    avatar: Icon(
                      CategoryIconHelper.fromKey(cat.icon),
                      size: 18,
                      color: selected ? scheme.primary : Color(cat.color),
                    ),
                    onSelected: (_) {
                      setState(() {
                        _categoryId = cat.id;
                        _categoryError = null;
                      });
                    },
                  );
                }).toList(),
              ),
              if (_categoryError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _categoryError!,
                  style: TextStyle(color: scheme.error, fontSize: 12),
                ),
              ],
              const SizedBox(height: 20),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    suffixIcon: Icon(Icons.calendar_today_rounded),
                  ),
                  child: Text(
                    AppDateUtils.formatDisplayDate(
                      AppDateUtils.toIsoDate(_selectedDate),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _noteController,
                maxLength: AppConstants.maxNoteLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'e.g. Canteen lunch',
                ),
                validator: AppValidators.validateNote,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_isEditing ? 'Save changes' : 'Save transaction'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
