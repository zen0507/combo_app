import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/finance_tables.dart';

part 'finance_dao.g.dart';

/// Aggregated financial summary for a given date range.
class FinanceSummary {
  const FinanceSummary({
    required this.totalIncome,
    required this.totalExpense,
    required this.transactionCount,
  });

  final double totalIncome;
  final double totalExpense;
  final int transactionCount;

  double get balance => totalIncome - totalExpense;
}

/// Joined transaction row paired with its optional category metadata.
class TransactionWithCategory {
  const TransactionWithCategory({
    required this.transaction,
    this.category,
  });

  final FinanceTransaction transaction;
  final FinanceCategory? category;
}

@DriftAccessor(
  tables: [FinanceCategories, FinanceTransactions, CategoryBudgets],
)
class FinanceDao extends DatabaseAccessor<AppDatabase> with _$FinanceDaoMixin {
  FinanceDao(super.db);

  Stream<List<FinanceCategory>> watchCategories({TransactionType? type}) {
    final query = select(financeCategories);
    if (type != null) {
      query.where((t) => t.type.equalsValue(type));
    }
    query.orderBy([
      (t) => OrderingTerm.desc(t.isDefault),
      (t) => OrderingTerm.asc(t.name),
    ]);
    return query.watch();
  }

  Future<List<FinanceCategory>> getAllCategories() {
    return (select(financeCategories)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<int> insertCategory(FinanceCategoriesCompanion entry) {
    return into(financeCategories).insert(entry);
  }

  Future<int> updateCategory(int id, FinanceCategoriesCompanion entry) {
    return (update(financeCategories)..where((t) => t.id.equals(id))).write(entry);
  }

  Future<int> deleteCategory(int id) {
    return (delete(financeCategories)..where((t) => t.id.equals(id))).go();
  }

  Stream<List<CategoryBudget>> watchCategoryBudgets({
    BudgetPeriodType? periodType,
    String? periodKey,
  }) {
    final query = select(categoryBudgets);
    if (periodType != null) {
      query.where((t) => t.periodType.equalsValue(periodType));
    }
    if (periodKey != null) {
      query.where((t) => t.periodKey.equals(periodKey));
    }
    return query.watch();
  }

  Future<List<CategoryBudget>> getAllCategoryBudgets() {
    return select(categoryBudgets).get();
  }

  Future<void> upsertCategoryBudget({
    required int categoryId,
    required BudgetPeriodType periodType,
    required String periodKey,
    required double amount,
  }) async {
    if (amount <= 0) {
      await clearCategoryBudget(
        categoryId: categoryId,
        periodType: periodType,
        periodKey: periodKey,
      );
      return;
    }

    final existing = await (select(categoryBudgets)
          ..where(
            (t) =>
                t.categoryId.equals(categoryId) &
                t.periodType.equalsValue(periodType) &
                t.periodKey.equals(periodKey),
          ))
        .getSingleOrNull();

    if (existing != null) {
      await (update(categoryBudgets)..where((t) => t.id.equals(existing.id)))
          .write(
        CategoryBudgetsCompanion(
          amount: Value(amount),
          updatedAt: Value(DateTime.now()),
        ),
      );
    } else {
      await into(categoryBudgets).insert(
        CategoryBudgetsCompanion.insert(
          categoryId: categoryId,
          periodType: periodType,
          periodKey: periodKey,
          amount: amount,
        ),
      );
    }
  }

  Future<int> clearCategoryBudget({
    required int categoryId,
    required BudgetPeriodType periodType,
    required String periodKey,
  }) {
    return (delete(categoryBudgets)
          ..where(
            (t) =>
                t.categoryId.equals(categoryId) &
                t.periodType.equalsValue(periodType) &
                t.periodKey.equals(periodKey),
          ))
        .go();
  }

  /// Atomically creates period budgets for [periodType] + [periodKey] while
  /// skipping any category that already has an entry for that period.
  Future<({List<int> createdCategoryIds, List<int> skippedCategoryIds})>
      insertMissingCategoryBudgetsBatch({
    required BudgetPeriodType periodType,
    required String periodKey,
    required List<({int categoryId, double amount})> items,
  }) {
    return transaction(() async {
      final existing = await (select(categoryBudgets)
            ..where(
              (t) =>
                  t.periodType.equalsValue(periodType) &
                  t.periodKey.equals(periodKey),
            ))
          .get();
      final existingCatIds = existing.map((b) => b.categoryId).toSet();

      final created = <int>[];
      final skipped = <int>[];

      for (final item in items) {
        if (item.amount <= 0) continue;
        if (existingCatIds.contains(item.categoryId)) {
          skipped.add(item.categoryId);
          continue;
        }
        existingCatIds.add(item.categoryId);
        await into(categoryBudgets).insert(
          CategoryBudgetsCompanion.insert(
            categoryId: item.categoryId,
            periodType: periodType,
            periodKey: periodKey,
            amount: item.amount,
          ),
        );
        created.add(item.categoryId);
      }

      return (createdCategoryIds: created, skippedCategoryIds: skipped);
    });
  }

  Stream<List<TransactionWithCategory>> watchTransactions({
    TransactionType? type,
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
    String searchQuery = '',
  }) {
    final joined = select(financeTransactions).join([
      leftOuterJoin(
        financeCategories,
        financeCategories.id.equalsExp(financeTransactions.categoryId),
      ),
    ]);

    joined.where(_buildTransactionFilter(
      type: type,
      categoryId: categoryId,
      startDate: startDate,
      endDate: endDate,
      searchQuery: searchQuery,
    ));

    joined.orderBy([
      OrderingTerm.desc(financeTransactions.transactionDate),
      OrderingTerm.desc(financeTransactions.id),
    ]);

    return joined.watch().map((rows) {
      return rows
          .map(
            (row) => TransactionWithCategory(
              transaction: row.readTable(financeTransactions),
              category: row.readTableOrNull(financeCategories),
            ),
          )
          .toList();
    });
  }

  Expression<bool> _buildTransactionFilter({
    TransactionType? type,
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
    String searchQuery = '',
  }) {
    Expression<bool> predicate = const Constant(true);
    if (type != null) {
      predicate = predicate & financeTransactions.type.equalsValue(type);
    }
    if (categoryId != null) {
      predicate =
          predicate & financeTransactions.categoryId.equals(categoryId);
    }
    if (startDate != null) {
      predicate = predicate &
          financeTransactions.transactionDate.isBiggerOrEqualValue(startDate);
    }
    if (endDate != null) {
      predicate = predicate &
          financeTransactions.transactionDate.isSmallerOrEqualValue(endDate);
    }
    final trimmed = searchQuery.trim();
    if (trimmed.isNotEmpty) {
      final pattern = '%$trimmed%';
      predicate = predicate &
          (financeTransactions.title.like(pattern) |
              financeTransactions.notes.like(pattern));
    }
    return predicate;
  }

  Future<List<FinanceTransaction>> getAllTransactions() {
    return (select(financeTransactions)
          ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]))
        .get();
  }

  Future<int> insertTransaction(FinanceTransactionsCompanion entry) {
    return into(financeTransactions).insert(entry);
  }

  Future<int> updateTransaction(int id, FinanceTransactionsCompanion entry) {
    return (update(financeTransactions)..where((t) => t.id.equals(id))).write(
      entry.copyWith(updatedAt: Value(DateTime.now())),
    );
  }

  Future<int> deleteTransaction(int id) {
    return (delete(financeTransactions)..where((t) => t.id.equals(id))).go();
  }

  Stream<FinanceSummary> watchSummary({
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final query = select(financeTransactions);
    query.where((t) {
      Expression<bool> predicate = const Constant(true);
      if (startDate != null) {
        predicate = predicate & t.transactionDate.isBiggerOrEqualValue(startDate);
      }
      if (endDate != null) {
        predicate = predicate & t.transactionDate.isSmallerOrEqualValue(endDate);
      }
      return predicate;
    });

    return query.watch().map((rows) {
      var income = 0.0;
      var expense = 0.0;
      for (final row in rows) {
        if (row.type == TransactionType.income) {
          income += row.amount;
        } else {
          expense += row.amount;
        }
      }
      return FinanceSummary(
        totalIncome: income,
        totalExpense: expense,
        transactionCount: rows.length,
      );
    });
  }
}
