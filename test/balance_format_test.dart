import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hesabak/main.dart';
import 'package:hesabak/services/database_helper.dart';
import 'mock_database_helper.dart';

void main() {
  setUp(() {
    DatabaseHelper.instance = InMemoryDatabaseHelper();
  });

  testWidgets('Balance format and Quick Settle flow works end-to-end',
      (WidgetTester tester) async {
    await tester.pumpWidget(const HesabakApp());
    await tester.pumpAndSettle();

    // Add a contact
    await tester.tap(find.byIcon(Icons.person_add));
    await tester.pumpAndSettle();

    final nameField = find.byType(TextField);
    expect(nameField, findsOneWidget);
    await tester.enterText(nameField, 'محمد');

    await tester.tap(find.text('تایید'));
    await tester.pumpAndSettle();

    expect(find.text('محمد'), findsOneWidget);

    // Open contact chat
    await tester.tap(find.text('محمد'));
    await tester.pumpAndSettle();

    // Enter a 10,000 Toman debt
    final amountField = find.byType(TextField).at(0);
    await tester.enterText(amountField, '10000');
    await tester.pump();

    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    // Amount appears in bubble and AppBar live balance
    expect(find.textContaining('10,000'), findsNWidgets(2));
    expect(find.text('تسویه سریع'), findsOneWidget);

    // Go back and verify dashboard + contact card balance
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.textContaining('10,000'), findsAtLeastNWidgets(1));
    expect(find.textContaining('بدهی شما'), findsOneWidget);

    // Reopen chat and use Quick Settle
    await tester.tap(find.text('محمد'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('تسویه سریع'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسویه کن'));
    await tester.pumpAndSettle();

    expect(find.text('تسویه'), findsOneWidget);
  });
}
