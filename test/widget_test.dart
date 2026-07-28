import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/app.dart';
import 'package:flutter_app/data/app_store.dart';
import 'package:flutter_app/data/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the adaptive home and switches to notes', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final store = await AppStore.load(database: database);
    addTearDown(store.dispose);

    await tester.pumpWidget(MomentApp(store: store));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(NavigationDestination, '今日'), findsOneWidget);
    expect(find.text('最近便签'), findsOneWidget);
    expect(find.text('下一个重要日子'), findsOneWidget);

    await tester.tap(find.widgetWithText(NavigationDestination, '便签'));
    await tester.pumpAndSettle();

    expect(find.text('我的便签'), findsOneWidget);
    expect(find.text('欢迎来到「拾光」'), findsOneWidget);
  });
}
