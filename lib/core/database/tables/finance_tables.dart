import 'package:drift/drift.dart';

/// Type of financial transaction or category.
enum TransactionType {
  income,
  expense,
}

/// Granularity for period-specific category budget allocations.
enum BudgetPeriodType {
  monthly,
  weekly,
  yearly,
}

/// Custom and default categories for income and expenses.
class FinanceCategories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get type => textEnum<TransactionType>()();
  TextColumn get iconName => text().withDefault(const Constant('category'))();
  IntColumn get colorValue => integer().withDefault(const Constant(0xFF1D5D9B))();
  RealColumn get budgetAmount => real().withDefault(const Constant(0.0))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Period-specific budget allocations for expense categories.
/// Each month (`yyyy-MM`), week (`yyyy-MM-dd`), and year (`yyyy`) maintains
/// its own independent budget record per category.
class CategoryBudgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().references(
        FinanceCategories,
        #id,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get periodType => textEnum<BudgetPeriodType>()();
  TextColumn get periodKey => text().withLength(min: 4, max: 16)();
  RealColumn get amount => real()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {categoryId, periodType, periodKey},
      ];
}

/// Income and expense ledger entries.
class FinanceTransactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 140)();
  RealColumn get amount => real()();
  TextColumn get type => textEnum<TransactionType>()();
  IntColumn get categoryId => integer().nullable().references(
        FinanceCategories,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get transactionDate => dateTime()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
