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
import 'finance_transaction_sheet.dart';

/// Dedicated All Transactions screen:
/// - Displays complete transaction history grouped by date
/// - Search by title, sort newest/oldest, filter by All/Income/Expenses & Date Range
/// - Clean searchable Category selector showing ONLY categories used in transactions,
///   created manually, or explicitly budgeted (deduplicated)
class AllTransactionsScreen extends ConsumerStatefulWidget {
  const AllTransactionsScreen({super.key});

  @override
  ConsumerState<AllTransactionsScreen> createState() =>
      _AllTransactionsScreenState();
}

class _AllTransactionsScreenState extends ConsumerState<AllTransactionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  TransactionType? _typeFilter;
  int? _categoryIdFilter;
  DateTimeRange? _dateRange;
  bool _newestFirst = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final allRows = ref.watch(financeAllTransactionsProvider).value ?? [];
    final activeCategories = ref.watch(financeActiveFilterCategoriesProvider);

    final query = _searchController.text.trim().toLowerCase();
    final filtered = allRows.where((row) {
      final tx = row.transaction;
      if (_typeFilter != null && tx.type != _typeFilter) return false;
      if (_categoryIdFilter != null && tx.categoryId != _categoryIdFilter) {
        return false;
      }
      if (_dateRange != null) {
        final start = DateTime(
          _dateRange!.start.year,
          _dateRange!.start.month,
          _dateRange!.start.day,
        );
        final end = DateTime(
          _dateRange!.end.year,
          _dateRange!.end.month,
          _dateRange!.end.day,
          23,
          59,
          59,
        );
        if (tx.transactionDate.isBefore(start) ||
            tx.transactionDate.isAfter(end)) {
          return false;
        }
      }
      if (query.isNotEmpty &&
          !tx.title.toLowerCase().contains(query) &&
          !(row.category?.name.toLowerCase().contains(query) ?? false)) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      final cmp = a.transaction.transactionDate
          .compareTo(b.transaction.transactionDate);
      if (cmp != 0) return _newestFirst ? -cmp : cmp;
      return _newestFirst
          ? b.transaction.id.compareTo(a.transaction.id)
          : a.transaction.id.compareTo(b.transaction.id);
    });

    final grouped = <DateTime, List<TransactionWithCategory>>{};
    for (final row in filtered) {
      final dt = row.transaction.transactionDate;
      final dayKey = DateTime(dt.year, dt.month, dt.day);
      grouped.putIfAbsent(dayKey, () => []).add(row);
    }
    final groupDates = grouped.keys.toList();

    final availableCategories = _typeFilter == null
        ? activeCategories
        : activeCategories.where((c) => c.type == _typeFilter).toList();

    if (_categoryIdFilter != null &&
        !availableCategories.any((c) => c.id == _categoryIdFilter)) {
      _categoryIdFilter = null;
    }

    final selectedCategory = _categoryIdFilter == null
        ? null
        : availableCategories
            .where((c) => c.id == _categoryIdFilter)
            .firstOrNull;

    return Scaffold(
      backgroundColor: MoneyDesignColors.offWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'All Transactions',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: MoneyDesignColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: _newestFirst ? 'Newest first' : 'Oldest first',
            onPressed: () => setState(() => _newestFirst = !_newestFirst),
            icon: const Icon(
              Icons.swap_vert_rounded,
              color: MoneyDesignColors.tealPrimary,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search transactions by title...',
                    prefixIcon: const Icon(Icons.search, size: 19),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () => setState(_searchController.clear),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                    isDense: true,
                    filled: true,
                    fillColor: MoneyDesignColors.offWhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: MoneyDesignColors.borderGrey,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: MoneyDesignColors.borderGrey,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChipButton(
                        label: 'All',
                        selected: _typeFilter == null,
                        onTap: () => setState(() {
                          _typeFilter = null;
                          _categoryIdFilter = null;
                        }),
                      ),
                      const SizedBox(width: 6),
                      _FilterChipButton(
                        label: 'Income',
                        selected: _typeFilter == TransactionType.income,
                        onTap: () => setState(() {
                          _typeFilter = TransactionType.income;
                          _categoryIdFilter = null;
                        }),
                      ),
                      const SizedBox(width: 6),
                      _FilterChipButton(
                        label: 'Expenses',
                        selected: _typeFilter == TransactionType.expense,
                        onTap: () => setState(() {
                          _typeFilter = TransactionType.expense;
                          _categoryIdFilter = null;
                        }),
                      ),
                      if (availableCategories.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        _FilterChipButton(
                          label: selectedCategory?.name ?? 'Category',
                          selected: selectedCategory != null,
                          trailingChevron: selectedCategory == null,
                          onTap: () =>
                              _openSearchableCategoryFilter(availableCategories),
                          onClear: selectedCategory == null
                              ? null
                              : () => setState(() => _categoryIdFilter = null),
                        ),
                      ],
                      const SizedBox(width: 6),
                      _FilterChipButton(
                        label: _dateRange == null
                            ? 'Date Range'
                            : '${DateFormat('d MMM').format(_dateRange!.start)} - ${DateFormat('d MMM').format(_dateRange!.end)}',
                        selected: _dateRange != null,
                        onTap: _pickDateRange,
                        onClear: _dateRange == null
                            ? null
                            : () => setState(() => _dateRange = null),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: MoneyDesignColors.borderGrey),

          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: EmptyStateView(
                        icon: Icons.receipt_long_outlined,
                        title: 'No Matching Transactions',
                        message: allRows.isEmpty
                            ? 'Add an income or expense to see your ledger here.'
                            : 'Try clearing your search or filters.',
                        actionLabel:
                            allRows.isEmpty ? 'Add Expense' : 'Clear Filters',
                        onAction: () {
                          if (allRows.isEmpty) {
                            showTransactionEditorSheet(context);
                          } else {
                            setState(() {
                              _searchController.clear();
                              _typeFilter = null;
                              _categoryIdFilter = null;
                              _dateRange = null;
                            });
                          }
                        },
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    itemCount: groupDates.length,
                    itemBuilder: (context, groupIndex) {
                      final day = groupDates[groupIndex];
                      final items = grouped[day]!;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                _formatGroupDate(day),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: MoneyDesignColors.mutedText,
                                ),
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: MoneyDesignColors.borderGrey,
                                ),
                              ),
                              child: Column(
                                children: [
                                  for (var i = 0; i < items.length; i++) ...[
                                    _AllTxRow(
                                      row: items[i],
                                      currencySymbol: prefs.currencySymbol,
                                      onTap: () => showTransactionDetailsSheet(
                                        context,
                                        row: items[i],
                                        currencySymbol: prefs.currencySymbol,
                                        onDelete: () => _deleteTransaction(
                                          items[i].transaction,
                                        ),
                                      ),
                                    ),
                                    if (i < items.length - 1)
                                      const Divider(
                                        height: 1,
                                        color: MoneyDesignColors.borderGrey,
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSearchableCategoryFilter(
    List<FinanceCategory> categories,
  ) async {
    final chosen = await showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _SearchableCategoryFilterSheet(
        categories: categories,
        selectedId: _categoryIdFilter,
      ),
    );
    if (chosen == null) return;
    setState(() => _categoryIdFilter = chosen == -1 ? null : chosen);
  }

  String _formatGroupDate(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('EEE, d MMM yyyy').format(day);
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _dateRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: now,
          ),
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  Future<void> _deleteTransaction(FinanceTransaction tx) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Transaction?',
      message: 'Remove "${tx.title}" from your ledger?',
    );
    if (ok) {
      await ref.read(financeRepositoryProvider).deleteTransaction(tx.id);
    }
  }
}

class _SearchableCategoryFilterSheet extends StatefulWidget {
  const _SearchableCategoryFilterSheet({
    required this.categories,
    required this.selectedId,
  });

  final List<FinanceCategory> categories;
  final int? selectedId;

  @override
  State<_SearchableCategoryFilterSheet> createState() =>
      _SearchableCategoryFilterSheetState();
}

class _SearchableCategoryFilterSheetState
    extends State<_SearchableCategoryFilterSheet> {
  final _queryController = TextEditingController();

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _queryController.text.trim().toLowerCase();
    final filtered = widget.categories
        .where((c) => q.isEmpty || c.name.toLowerCase().contains(q))
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Filter by Category',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: MoneyDesignColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          if (widget.categories.length > 4) ...[
            const SizedBox(height: 6),
            TextField(
              controller: _queryController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search categories...',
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
          ],
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  dense: true,
                  title: const Text(
                    'All Categories',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: widget.selectedId == null
                      ? const Icon(
                          Icons.check,
                          color: MoneyDesignColors.tealPrimary,
                          size: 18,
                        )
                      : null,
                  onTap: () => Navigator.pop(context, -1),
                ),
                const Divider(height: 1),
                for (final cat in filtered)
                  ListTile(
                    dense: true,
                    title: Text(cat.name),
                    trailing: widget.selectedId == cat.id
                        ? const Icon(
                            Icons.check,
                            color: MoneyDesignColors.tealPrimary,
                            size: 18,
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

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onClear,
    this.trailingChevron = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final bool trailingChevron;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? MoneyDesignColors.tealPrimary
              : MoneyDesignColors.offWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? MoneyDesignColors.tealPrimary
                : MoneyDesignColors.borderGrey,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : MoneyDesignColors.textPrimary,
              ),
            ),
            if (trailingChevron) ...[
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down,
                size: 15,
                color: MoneyDesignColors.mutedText,
              ),
            ],
            if (onClear != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onClear,
                child: Icon(
                  Icons.close,
                  size: 14,
                  color: selected ? Colors.white : MoneyDesignColors.mutedText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AllTxRow extends StatelessWidget {
  const _AllTxRow({
    required this.row,
    required this.currencySymbol,
    required this.onTap,
  });

  final TransactionWithCategory row;
  final String currencySymbol;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tx = row.transaction;
    final isIncome = tx.type == TransactionType.income;
    final categoryName = row.category?.name ?? 'Uncategorized';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: isIncome
                    ? MoneyDesignColors.incomeGreen
                    : MoneyDesignColors.expenseRed,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: MoneyDesignColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: MoneyDesignColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${isIncome ? '+' : '-'} ${AppFormatters.currency(tx.amount, symbol: currencySymbol)}',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: isIncome
                    ? MoneyDesignColors.incomeGreen
                    : MoneyDesignColors.expenseRed,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
