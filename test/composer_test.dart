import 'package:flutter_test/flutter_test.dart';
import 'package:hesabak/models/contact.dart';
import 'package:hesabak/models/transaction.dart';
import 'package:hesabak/screens/transaction_chat_screen.dart';
import 'package:hesabak/services/database_helper.dart';
import 'package:material_ui/material_ui.dart';
import 'mock_database_helper.dart';

void main() {
  late Contact contact;

  setUp(() {
    DatabaseHelper.instance = InMemoryDatabaseHelper();
    contact = Contact(
      id: 'c1',
      name: 'Ali',
      transactions: [
        FinancialTransaction(
          id: 't1',
          type: TransactionType.credit,
          amount: 850000,
          currency: Currency.rial,
          description: 'Cafe',
          dateTime: DateTime.now(),
        ),
        FinancialTransaction(
          id: 't2',
          type: TransactionType.event,
          description: 'Trip',
          dateTime: DateTime.now(),
        ),
      ],
    );
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(360, 740)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester
        .pumpWidget(MaterialApp(home: TransactionChatScreen(contact: contact)))
        .then((_) => tester.pumpAndSettle());
  }

  double composerHeight(WidgetTester tester) =>
      tester.getSize(find.byType(TextFieldTapRegion).first).height;

  testWidgets('Composer is one row until it is used', (tester) async {
    await open(tester);
    expect(find.byType(TextField), findsOneWidget);
    expect(composerHeight(tester), lessThan(70));

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));

    // Quick amounts are inside the tap region and keep the composer open.
    await tester.tap(find.textContaining('+50K'));
    await tester.pumpAndSettle();
    expect(find.text('50,000'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('Hiding the keyboard collapses an empty composer', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(composerHeight(tester), lessThan(70));
  });

  testWidgets('Type button records a credit from the collapsed row', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Type: Debt. Tap to change'));
    await tester.pumpAndSettle();
    expect(find.text('Credit amount'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '2500');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(contact.transactions.last.type, TransactionType.credit);
    expect(contact.transactions.last.amount, 25000);
  });

  testWidgets('An amount can be edited', (tester) async {
    await open(tester);
    await tester.tap(find.text('Cafe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Transaction'), findsOneWidget);

    final sheet = find.byType(BottomSheet);
    final fields = find.descendant(of: sheet, matching: find.byType(TextField));
    await tester.enterText(fields.first, '90000');
    await tester.enterText(fields.last, 'Tea');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final edited = contact.transactions.firstWhere((t) => t.id == 't1');
    expect(edited.amount, 900000);
    expect(edited.description, 'Tea');
    expect(edited.type, TransactionType.credit);
  });

  testWidgets('An event can be edited but not emptied', (tester) async {
    await open(tester);
    await tester.tap(find.text('Trip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    final field = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Event'), findsOneWidget);

    await tester.enterText(field, 'Trip ended');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Trip ended'), findsOneWidget);
  });

  testWidgets('Search finds amounts and back closes it first', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '۸۵,۰۰۰');
    await tester.pumpAndSettle();
    expect(find.text('Cafe'), findsOneWidget);
    expect(find.text('Trip'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TransactionChatScreen), findsOneWidget);
    expect(find.text('Trip'), findsOneWidget);
  });
}
