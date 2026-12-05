import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'finance_charts.dart';

/// Opens the minimalistic Add / Edit Expense/Income form bottom sheet.
Future<void> showTransactionEditorSheet(
  BuildContext context, {
  FinanceTransaction? existing,
  TransactionType initialType = TransactionType.expense,
  int? initialCategoryId,
  DateTime? initialDate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _TransactionEditorSheet(
      existing: existing,
      initialType: existing?.type ?? initialType,
      initialCategoryId: existing?.categoryId ?? initialCategoryId,
      initialDate: existing?.transactionDate ?? initialDate,
    ),
  );
}

/// Opens a clean Transaction Details bottom sheet with Edit & Delete actions.
Future<void> showTransactionDetailsSheet(
  BuildContext context, {
  required TransactionWithCategory row,
  required String currencySymbol,
  required Future<void> Function() onDelete,
}) {
  final tx = row.transaction;
  final isIncome = tx.type == TransactionType.income;
  final categoryName = row.category?.name ?? 'Uncategorized';

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tx.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: MoneyDesignColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${isIncome ? '+' : '-'} ${AppFormatters.currency(tx.amount, symbol: currencySymbol)}',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: isIncome
                      ? MoneyDesignColors.incomeGreen
                      : MoneyDesignColors.expenseRed,
                ),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: MoneyDesignColors.borderGrey),
              const SizedBox(height: 12),
              _DetailRow(
                label: 'Type',
                value: isIncome ? 'Income' : 'Expense',
              ),
              _DetailRow(label: 'Category', value: categoryName),
              _DetailRow(
                label: 'Date',
                value: DateFormat('EEE, d MMM yyyy').format(tx.transactionDate),
              ),
              if (tx.notes != null && tx.notes!.trim().isNotEmpty)
                _DetailRow(label: 'Notes', value: tx.notes!.trim()),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: MoneyDesignColors.expenseRed,
                        side: BorderSide(
                          color: MoneyDesignColors.expenseRed
                              .withValues(alpha: 0.4),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await onDelete();
                      },
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Delete'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: MoneyDesignColors.tealPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        showTransactionEditorSheet(context, existing: tx);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: MoneyDesignColors.mutedText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: MoneyDesignColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionEditorSheet extends ConsumerStatefulWidget {
  const _TransactionEditorSheet({
    this.existing,
    required this.initialType,
    this.initialCategoryId,
    this.initialDate,
  });

  final FinanceTransaction? existing;
  final TransactionType initialType;
  final int? initialCategoryId;
  final DateTime? initialDate;

  @override
  ConsumerState<_TransactionEditorSheet> createState() =>
      _TransactionEditorSheetState();
}

class _TransactionEditorSheetState
    extends ConsumerState<_TransactionEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  late TransactionType _type;
  int? _categoryId;
  late DateTime _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _categoryId = widget.initialCategoryId;
    _date = widget.initialDate ?? DateTime.now();
    _titleController =
        TextEditingController(text: widget.existing?.title ?? '');
    _amountController = TextEditingController(
      text: widget.existing != null
          ? widget.existing!.amount.toStringAsFixed(2)
          : '',
    );
    _notesController =
        TextEditingController(text: widget.existing?.notes ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final budgetOverview = ref.watch(financeBudgetOverviewProvider);
    final categories = (ref.watch(financeCategoriesProvider).value ?? [])
        .where((c) => c.type == _type)
        .toList();
    final allTx = ref.watch(financeAllTransactionsProvider).value ?? [];

    final budgetByCatId = {
      for (final b in budgetOverview.categories) b.category.id: b,
    };
    final selectedBudgetStatus =
        _type == TransactionType.expense && _categoryId != null
            ? budgetByCatId[_categoryId]
            : null;
    final enteredAmount = double.tryParse(_amountController.text.trim()) ?? 0.0;

    if (_categoryId != null && !categories.any((c) => c.id == _categoryId)) {
      _categoryId = null;
    }

    final selectedCategory = _categoryId == null
        ? null
        : categories.where((c) => c.id == _categoryId).firstOrNull;

    final headerTitle = widget.existing != null
        ? 'Edit ${_type == TransactionType.income ? 'Income' : 'Expense'}'
        : (_type == TransactionType.income ? 'Add Income' : 'Add Expense');

    // Recently used category IDs for the active type
    final recentCatIds = <int>[];
    for (final row in allTx) {
      if (row.transaction.type == _type &&
          row.transaction.categoryId != null &&
          !recentCatIds.contains(row.transaction.categoryId)) {
        recentCatIds.add(row.transaction.categoryId!);
        if (recentCatIds.length >= 4) break;
      }
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      headerTitle,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: MoneyDesignColors.textPrimary,
                      ),
                    ),
                  ),
                  if (widget.existing != null)
                    IconButton(
                      tooltip: 'Delete Transaction',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: MoneyDesignColors.expenseRed,
                      ),
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Delete Transaction?',
                          message:
                              'Remove "${widget.existing!.title}" from your ledger?',
                        );
                        if (ok && context.mounted) {
                          await ref
                              .read(financeRepositoryProvider)
                              .deleteTransaction(widget.existing!.id);
                          if (context.mounted) Navigator.pop(context);
                        }
                      },
                    ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Expense / Income switch
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: MoneyDesignColors.offWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MoneyDesignColors.borderGrey),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _TypeSwitchTab(
                        label: 'Expense',
                        selected: _type == TransactionType.expense,
                        onTap: () => setState(() {
                          _type = TransactionType.expense;
                          _categoryId = null;
                        }),
                      ),
                    ),
                    Expanded(
                      child: _TypeSwitchTab(
                        label: 'Income',
                        selected: _type == TransactionType.income,
                        onTap: () => setState(() {
                          _type = TransactionType.income;
                          _categoryId = null;
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: _minimalDecoration(
                  labelText: 'Title',
                  hintText: _type == TransactionType.expense
                      ? 'e.g. Groceries, Bus Ticket'
                      : 'e.g. Monthly Salary',
                ),
                validator: (val) => val == null || val.trim().isEmpty
                    ? 'Enter a title'
                    : null,
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _amountController,
                onChanged: (_) => setState(() {}),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(
                  color: MoneyDesignColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
                decoration: _minimalDecoration(
                  labelText: 'Amount',
                  prefixText: '${prefs.currencySymbol} ',
                  suffixIcon: _amountController.text.isEmpty
                      ? null
                      : TextButton(
                          onPressed: () => setState(_amountController.clear),
                          child: const Text(
                            'Clear',
                            style: TextStyle(
                              color: MoneyDesignColors.tealPrimary,
                            ),
                          ),
                        ),
                ),
                validator: (val) {
                  final parsed = double.tryParse(val?.trim() ?? '');
                  if (parsed == null || parsed <= 0) {
                    return 'Amount must be greater than zero';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Searchable Category Picker Field + Quick New Category Button
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const Key('tx_category_selector'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _openCategoryPicker(
                        categories,
                        recentCatIds,
                      ),
                      child: InputDecorator(
                        decoration: _minimalDecoration(labelText: 'Category'),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                selectedCategory?.name ?? 'Select Category',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: selectedCategory != null
                                      ? MoneyDesignColors.textPrimary
                                      : MoneyDesignColors.mutedText,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.search,
                              size: 18,
                              color: MoneyDesignColors.mutedText,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: MoneyDesignColors.tealPrimary,
                        side: const BorderSide(
                          color: MoneyDesignColors.borderGrey,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: _createQuickCategory,
                      child: const Icon(Icons.add, size: 20),
                    ),
                  ),
                ],
              ),
              if (selectedBudgetStatus != null &&
                  selectedBudgetStatus.allocated > 0) ...[
                const SizedBox(height: 8),
                Builder(
                  builder: (_) {
                    final delta = widget.existing == null ? enteredAmount : 0.0;
                    final afterThis = selectedBudgetStatus.remaining - delta;
                    final over = afterThis < 0;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: over
                            ? MoneyDesignColors.expenseRed
                                .withValues(alpha: 0.08)
                            : MoneyDesignColors.offWhite,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: over
                              ? MoneyDesignColors.expenseRed
                                  .withValues(alpha: 0.3)
                              : MoneyDesignColors.borderGrey,
                        ),
                      ),
                      child: Text(
                        over
                            ? 'Exceeds ${selectedBudgetStatus.category.name} budget by ${AppFormatters.currency(-afterThis, symbol: prefs.currencySymbol)}'
                            : '${selectedBudgetStatus.category.name}: ${AppFormatters.currency(afterThis, symbol: prefs.currencySymbol)} remaining of ${AppFormatters.currency(selectedBudgetStatus.allocated, symbol: prefs.currencySymbol)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: over
                              ? MoneyDesignColors.expenseRed
                              : MoneyDesignColors.tealPrimary,
                        ),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 12),

              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: _minimalDecoration(labelText: 'Date'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          DateFormat('EEE, d MMM yyyy').format(_date),
                          style: const TextStyle(
                            fontSize: 14,
                            color: MoneyDesignColors.textPrimary,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                        color: MoneyDesignColors.mutedText,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: _minimalDecoration(
                  labelText: 'Description (optional)',
                  hintText: 'Note or payment method (e.g. UPI, Cash)',
                ),
              ),
              const SizedBox(height: 16),

              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: MoneyDesignColors.tealPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _saving ? null : _save,
                child: Text(
                  widget.existing == null
                      ? 'Save Transaction'
                      : 'Update Transaction',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCategoryPicker(
    List<FinanceCategory> categories,
    List<int> recentCatIds,
  ) async {
    final chosenId = await showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _CategorySearchPickerSheet(
        type: _type,
        categories: categories,
        recentCategoryIds: recentCatIds,
        selectedCategoryId: _categoryId,
        onCreateCustom: (name) => ref.read(financeRepositoryProvider).createCategory(
              name: name,
              type: _type,
              budgetAmount: 0.0,
              colorValue: _type == TransactionType.income
                  ? MoneyDesignColors.incomeGreen.toARGB32()
                  : MoneyDesignColors.tealPrimary.toARGB32(),
            ),
      ),
    );
    if (chosenId != null && mounted) {
      setState(() => _categoryId = chosenId == -1 ? null : chosenId);
    }
  }

  InputDecoration _minimalDecoration({
    required String labelText,
    String? hintText,
    String? prefixText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixText: prefixText,
      suffixIcon: suffixIcon,
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: MoneyDesignColors.borderGrey),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: MoneyDesignColors.tealPrimary,
          width: 1.4,
        ),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
        );
      });
    }
  }

  Future<void> _createQuickCategory() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _QuickCategoryDialog(type: _type),
    );
    if (name == null || name.isEmpty) return;
    final newId = await ref.read(financeRepositoryProvider).createCategory(
          name: name,
          type: _type,
          budgetAmount: 0.0,
          colorValue: _type == TransactionType.income
              ? MoneyDesignColors.incomeGreen.toARGB32()
              : MoneyDesignColors.tealPrimary.toARGB32(),
        );
    if (mounted) {
      setState(() => _categoryId = newId);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final repo = ref.read(financeRepositoryProvider);
    final amount = double.parse(_amountController.text.trim());
    final existing = widget.existing;

    if (existing == null) {
      await repo.addTransaction(
        title: _titleController.text.trim(),
        amount: amount,
        type: _type,
        categoryId: _categoryId,
        notes: _notesController.text,
        transactionDate: _date,
      );
    } else {
      await repo.updateTransaction(
        id: existing.id,
        title: _titleController.text.trim(),
        amount: amount,
        type: _type,
        categoryId: _categoryId,
        notes: _notesController.text,
        transactionDate: _date,
      );
    }
    if (mounted) {
      Navigator.pop(context);
    }
  }
}

class _CategorySearchPickerSheet extends StatefulWidget {
  const _CategorySearchPickerSheet({
    required this.type,
    required this.categories,
    required this.recentCategoryIds,
    required this.selectedCategoryId,
    required this.onCreateCustom,
  });

  final TransactionType type;
  final List<FinanceCategory> categories;
  final List<int> recentCategoryIds;
  final int? selectedCategoryId;
  final Future<int> Function(String name) onCreateCustom;

  @override
  State<_CategorySearchPickerSheet> createState() =>
      _CategorySearchPickerSheetState();
}

class _CategorySearchPickerSheetState
    extends State<_CategorySearchPickerSheet> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchController.text.trim().toLowerCase();
    final filtered = widget.categories
        .where((c) => q.isEmpty || c.name.toLowerCase().contains(q))
        .toList();
    final exactMatch = widget.categories.any(
      (c) => c.name.trim().toLowerCase() == q,
    );
    final recentCats = widget.recentCategoryIds
        .map((id) => widget.categories.where((c) => c.id == id).firstOrNull)
        .whereType<FinanceCategory>()
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.type == TransactionType.expense
                ? 'Select Expense Category'
                : 'Select Income Category',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: MoneyDesignColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search or type new category...',
              prefixIcon: const Icon(Icons.search, size: 18),
              isDense: true,
              filled: true,
              fillColor: MoneyDesignColors.offWhite,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: MoneyDesignColors.borderGrey,
                ),
              ),
            ),
          ),
          if (q.isEmpty && recentCats.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Recently Used',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: MoneyDesignColors.mutedText,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final cat in recentCats)
                  ActionChip(
                    label: Text(cat.name),
                    backgroundColor: MoneyDesignColors.offWhite,
                    onPressed: () => Navigator.pop(context, cat.id),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: ListView(
              shrinkWrap: true,
              children: [
                if (q.isNotEmpty && !exactMatch)
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.add_circle_outline,
                      color: MoneyDesignColors.tealPrimary,
                    ),
                    title: Text(
                      'Create "${_searchController.text.trim()}"',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: MoneyDesignColors.tealPrimary,
                      ),
                    ),
                    onTap: () async {
                      final newId = await widget.onCreateCustom(
                        _searchController.text.trim(),
                      );
                      if (context.mounted) Navigator.pop(context, newId);
                    },
                  ),
                for (final cat in filtered)
                  ListTile(
                    dense: true,
                    title: Text(cat.name),
                    trailing: widget.selectedCategoryId == cat.id
                        ? const Icon(
                            Icons.check,
                            size: 18,
                            color: MoneyDesignColors.tealPrimary,
                          )
                        : null,
                    onTap: () => Navigator.pop(context, cat.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeSwitchTab extends StatelessWidget {
  const _TypeSwitchTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? MoneyDesignColors.tealPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : MoneyDesignColors.mutedText,
          ),
        ),
      ),
    );
  }
}

class _QuickCategoryDialog extends StatefulWidget {
  const _QuickCategoryDialog({required this.type});

  final TransactionType type;

  @override
  State<_QuickCategoryDialog> createState() => _QuickCategoryDialogState();
}

class _QuickCategoryDialogState extends State<_QuickCategoryDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.type == TransactionType.expense
            ? 'New Expense Category'
            : 'New Income Category',
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Category Name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: MoneyDesignColors.tealPrimary,
          ),
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
