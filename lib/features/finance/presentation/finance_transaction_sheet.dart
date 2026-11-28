import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../data/finance_repository.dart';
import '../viewmodel/finance_viewmodel.dart';
import 'finance_charts.dart';

/// Opens the Add / Edit Expense/Income screen matching Image 1:
/// - Curved teal header (#429690 -> #2A7C76) with decorative rings
/// - Overlapping white rounded-20 card
/// - NAME, AMOUNT (teal border + Clear button), CATEGORY, DATE, and NOTES
Future<void> showTransactionEditorSheet(
  BuildContext context, {
  FinanceTransaction? existing,
  TransactionType initialType = TransactionType.expense,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TransactionEditorSheet(
      existing: existing,
      initialType: existing?.type ?? initialType,
    ),
  );
}

class _TransactionEditorSheet extends ConsumerStatefulWidget {
  const _TransactionEditorSheet({
    this.existing,
    required this.initialType,
  });

  final FinanceTransaction? existing;
  final TransactionType initialType;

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
    _categoryId = widget.existing?.categoryId;
    _date = widget.existing?.transactionDate ?? DateTime.now();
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
    final categories = (ref.watch(financeCategoriesProvider).value ?? [])
        .where((c) => c.type == _type)
        .toList();

    if (_categoryId != null && !categories.any((c) => c.id == _categoryId)) {
      _categoryId = null;
    }

    final headerTitle = widget.existing != null
        ? 'Edit ${_type == TransactionType.income ? 'Income' : 'Expense'}'
        : (_type == TransactionType.income ? 'Add Income' : 'Add Expense');

    return Container(
      color: MoneyDesignColors.background,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Curved Teal Header with decorative translucent rings
            Stack(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 18, 12, 54),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        MoneyDesignColors.tealTop,
                        MoneyDesignColors.tealBottom,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.elliptical(280, 36),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          headerTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (widget.existing != null)
                        IconButton(
                          tooltip: 'Delete Transaction',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.white,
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
                        )
                      else
                        PopupMenuButton<TransactionType>(
                          icon: const Icon(
                            Icons.more_horiz,
                            color: Colors.white,
                          ),
                          onSelected: (selected) {
                            setState(() {
                              _type = selected;
                              _categoryId = null;
                            });
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: TransactionType.expense,
                              child: Text('Switch to Expense'),
                            ),
                            PopupMenuItem(
                              value: TransactionType.income,
                              child: Text('Switch to Income'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                Positioned(
                  top: -30,
                  left: -20,
                  child: IgnorePointer(
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 24,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Floating White Form Card overlapping curved header
            Transform.translate(
              offset: const Offset(0, -32),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Expense / Income quick switch pills
                        Row(
                          children: [
                            Expanded(
                              child: _TypePillButton(
                                label: 'Expense',
                                selected: _type == TransactionType.expense,
                                onTap: () => setState(() {
                                  _type = TransactionType.expense;
                                  _categoryId = null;
                                }),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _TypePillButton(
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
                        const SizedBox(height: 18),

                        const _FieldLabel('NAME'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _titleController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _cleanFieldDecoration(
                            labelText: 'Title',
                            hintText: 'e.g. Groceries or Salary',
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Enter a title'
                              : null,
                        ),
                        const SizedBox(height: 16),

                        const _FieldLabel('AMOUNT'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: const TextStyle(
                            color: MoneyDesignColors.tealPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Amount',
                            prefixText: '${prefs.currencySymbol} ',
                            prefixStyle: const TextStyle(
                              color: MoneyDesignColors.tealPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            suffixIcon: TextButton(
                              onPressed: () => _amountController.clear(),
                              child: const Text(
                                'Clear',
                                style: TextStyle(
                                  color: MoneyDesignColors.tealPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: MoneyDesignColors.tealPrimary,
                                width: 1.4,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: MoneyDesignColors.tealPrimary,
                                width: 1.8,
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          validator: (val) {
                            final parsed = double.tryParse(val?.trim() ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Enter a positive amount';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        const _FieldLabel('CATEGORY'),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int?>(
                                initialValue: _categoryId,
                                decoration: _cleanFieldDecoration(
                                  labelText: 'Category',
                                ),
                                items: [
                                  const DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text('Uncategorized'),
                                  ),
                                  for (final cat in categories)
                                    DropdownMenuItem<int?>(
                                      value: cat.id,
                                      child: Text(cat.name),
                                    ),
                                ],
                                onChanged: (val) =>
                                    setState(() => _categoryId = val),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Add Custom Category',
                              style: IconButton.styleFrom(
                                backgroundColor: MoneyDesignColors.tileBg,
                                foregroundColor: MoneyDesignColors.tealPrimary,
                              ),
                              onPressed: _createQuickCategory,
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        const _FieldLabel('DATE'),
                        const SizedBox(height: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _pickDate,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: MoneyDesignColors.borderGrey,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    DateFormat('EEE, d MMM yyyy').format(_date),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Color(0xFF444444),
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
                        const SizedBox(height: 16),

                        const _FieldLabel('NOTES'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _notesController,
                          maxLines: 2,
                          decoration: _cleanFieldDecoration(
                            labelText: 'Add Invoice / Notes',
                            hintText: 'Optional receipt or invoice note',
                          ),
                        ),
                        const SizedBox(height: 20),

                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: MoneyDesignColors.tealPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _cleanFieldDecoration({
    required String labelText,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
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
          width: 1.5,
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
    if (name != null && name.isNotEmpty) {
      final newId = await ref.read(financeRepositoryProvider).createCategory(
            name: name,
            type: _type,
            colorValue: _type == TransactionType.income
                ? MoneyDesignColors.incomeGreen.toARGB32()
                : MoneyDesignColors.expenseRed.toARGB32(),
          );
      if (mounted) {
        setState(() => _categoryId = newId);
      }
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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.7,
        color: MoneyDesignColors.mutedText,
      ),
    );
  }
}

class _TypePillButton extends StatelessWidget {
  const _TypePillButton({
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
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? MoneyDesignColors.tealPrimary
              : MoneyDesignColors.tileBg,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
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
      title: Text('New ${widget.type.name} category'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Category Name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
