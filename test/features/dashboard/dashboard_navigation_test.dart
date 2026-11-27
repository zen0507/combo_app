import 'package:combo_app/app.dart';
import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestDatabaseNotifier extends AppDatabaseNotifier {
  _TestDatabaseNotifier(this._db);
  final AppDatabase _db;

  @override
  AppDatabase build() {
    ref.onDispose(() => _db.close());
    return _db;
  }
}

void main() {
  testWidgets('Dashboard renders and bottom navigation switches modules',
      (tester) async {
    final testDb = AppDatabase.forTesting(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(testDb)),
        ],
        child: const ComboApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Combo App'), findsOneWidget);
    expect(find.text('Net Balance'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Upcoming Deadlines'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Upcoming Deadlines'), findsOneWidget);

    await tester.tap(find.text('Vault'));
    await tester.pumpAndSettle();
    expect(find.text('Personal Vault'), findsWidgets);

    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();
    expect(find.text('Finance Management'), findsWidgets);

    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Task Management'), findsWidgets);

    // Unmount and flush Drift StreamQueryStore cleanup timers.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
