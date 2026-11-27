import 'package:combo_app/app.dart';
import 'package:combo_app/core/constants/app_constants.dart';
import 'package:combo_app/core/database/app_database.dart';
import 'package:combo_app/core/database/database_provider.dart';
import 'package:combo_app/core/utils/formatters.dart';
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
  testWidgets('ComboApp renders dashboard with database override',
      (WidgetTester tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseNotifier(db)),
        ],
        child: const ComboApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.appName), findsOneWidget);

    // Unmount widget tree and flush Drift's zero-duration stream cleanup timer.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  test('AppFormatters formats currency and file sizes accurately', () {
    expect(AppFormatters.currency(1250.5), r'$1,250.50');
    expect(AppFormatters.currency(-42.1, symbol: '€'), '-€42.10');
    expect(AppFormatters.fileSize(512), '512 B');
    expect(AppFormatters.fileSize(2048), '2.0 KB');
    expect(AppFormatters.fileSize(5 * 1024 * 1024), '5.0 MB');
  });
}
