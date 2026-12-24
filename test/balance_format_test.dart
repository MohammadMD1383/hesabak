import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hesabak/main.dart';
import 'package:hesabak/models/contact.dart';
import 'package:hesabak/screens/transaction_chat_screen.dart';
import 'package:hesabak/services/database_helper.dart';
import 'mock_database_helper.dart';

void main() {
  setUp(() {
    DatabaseHelper.instance = InMemoryDatabaseHelper();
  });

  testWidgets('Balance format and Quick Settle flow works end-to-end',
      (WidgetTester tester) async {
    // Phone-sized: the default 800x600 surface hides the list below the fold.
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const HesabakApp());
    await tester.pumpAndSettle();

    // Add a contact
    await tester.tap(find.byIcon(Icons.person_add));
    await tester.pumpAndSettle();

    final nameField = find.byType(TextField);
    expect(nameField, findsOneWidget);
    await tester.enterText(nameField, 'محمد');
    await tester.pump();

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

  testWidgets('Typing an amount leaves the note field usable',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await DatabaseHelper.instance
        .insertContact(Contact(id: 'c1', name: 'Ali', transactions: []));

    await tester.pumpWidget(const HesabakApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '2500');
    // The note field appears once an amount is being entered.
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'چای');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(find.text('چای'), findsOneWidget);
    expect(find.textContaining('2,500'), findsNWidgets(2));
  });

  testWidgets('Composer fits a short phone with the keyboard open',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    final contact = Contact(id: 'c1', name: 'Ali', transactions: []);

    await tester.pumpWidget(
      MaterialApp(home: TransactionChatScreen(contact: contact)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '2500');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(contact.transactions, hasLength(1));
  });
}
