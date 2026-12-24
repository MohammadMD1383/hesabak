import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hesabak/main.dart';
import 'package:hesabak/services/database_helper.dart';
import 'package:hesabak/widgets/shapes.dart';
import 'mock_database_helper.dart';

void main() {
  setUp(() {
    DatabaseHelper.instance = InMemoryDatabaseHelper();
  });

  testWidgets('App starts and shows empty state', (WidgetTester tester) async {
    await tester.pumpWidget(const HesabakApp());
    await tester.pumpAndSettle();

    expect(find.text('حسابک'), findsOneWidget);
    expect(find.text('هنوز مخاطبی اضافه نشده است'), findsOneWidget);
    expect(find.byIcon(Icons.person_add), findsOneWidget);
  });

  testWidgets('Add contact dialog opens', (WidgetTester tester) async {
    await tester.pumpWidget(const HesabakApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_add));
    await tester.pumpAndSettle();

    expect(find.text('افزودن مخاطب جدید'), findsOneWidget);
  });

  testWidgets('Settings screen opens and renders appearance and backup cards',
      (WidgetTester tester) async {
    await tester.pumpWidget(const HesabakApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    // Page title and navigation label.
    expect(find.text('تنظیمات'), findsNWidgets(2));
    expect(find.text('ظاهر و شخصی‌سازی'), findsOneWidget);
    expect(find.text('زبان و واحد پول'), findsOneWidget);
  });

  testWidgets('Back returns to the accounts tab before leaving the app',
      (WidgetTester tester) async {
    await tester.pumpWidget(const HesabakApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.donut_large_outlined));
    await tester.pumpAndSettle();
    expect(find.text('نمای کلی مالی'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('نمای کلی مالی'), findsNothing);
    expect(find.text('هنوز مخاطبی اضافه نشده است'), findsOneWidget);
  });

  test('Every picked avatar style is stored and shown as picked', () {
    for (var i = 0; i < AvatarStyle.all.length; i++) {
      final stored = AvatarStyle.storedIndex(i);
      expect(AvatarStyle.indexFor('any-id', stored), i);
    }
  });
}
