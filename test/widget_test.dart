import 'package:combo_app/app.dart';
import 'package:combo_app/core/constants/app_constants.dart';
import 'package:combo_app/core/utils/formatters.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ComboApp renders bootstrap shell', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: ComboApp(),
      ),
    );
    expect(find.text(AppConstants.appName), findsOneWidget);
  });

  test('AppFormatters formats currency and file sizes accurately', () {
    expect(AppFormatters.currency(1250.5), r'$1,250.50');
    expect(AppFormatters.currency(-42.1, symbol: '€'), '-€42.10');
    expect(AppFormatters.fileSize(512), '512 B');
    expect(AppFormatters.fileSize(2048), '2.0 KB');
    expect(AppFormatters.fileSize(5 * 1024 * 1024), '5.0 MB');
  });
}
