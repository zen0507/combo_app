// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'finance_dao.dart';

// ignore_for_file: type=lint
mixin _$FinanceDaoMixin on DatabaseAccessor<AppDatabase> {
  $FinanceCategoriesTable get financeCategories =>
      attachedDatabase.financeCategories;
  $FinanceTransactionsTable get financeTransactions =>
      attachedDatabase.financeTransactions;
  $CategoryBudgetsTable get categoryBudgets => attachedDatabase.categoryBudgets;
  FinanceDaoManager get managers => FinanceDaoManager(this);
}

class FinanceDaoManager {
  final _$FinanceDaoMixin _db;
  FinanceDaoManager(this._db);
  $$FinanceCategoriesTableTableManager get financeCategories =>
      $$FinanceCategoriesTableTableManager(
        _db.attachedDatabase,
        _db.financeCategories,
      );
  $$FinanceTransactionsTableTableManager get financeTransactions =>
      $$FinanceTransactionsTableTableManager(
        _db.attachedDatabase,
        _db.financeTransactions,
      );
  $$CategoryBudgetsTableTableManager get categoryBudgets =>
      $$CategoryBudgetsTableTableManager(
        _db.attachedDatabase,
        _db.categoryBudgets,
      );
}
