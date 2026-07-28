import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/theme/app_theme.dart';
import 'package:flutter_app/ui/dialogs/chinese_calendar_dialog.dart';

void main() {
  testWidgets('calendar displays Chinese lunar and almanac information', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showChineseCalendarPicker(
                  context: context,
                  initialDate: DateTime(2026, 2, 17),
                  firstDate: DateTime(2025),
                  lastDate: DateTime(2027, 12, 31),
                  title: '选择目标日期',
                ),
                child: const Text('选择日期'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('选择日期'));
    await tester.pumpAndSettle();

    expect(find.text('公历 · 农历 · 黄历'), findsOneWidget);
    expect(find.text('2026 年 2 月'), findsOneWidget);
    expect(find.textContaining('农历 丙午年 正月初一'), findsOneWidget);
    expect(find.text('春节'), findsWidgets);
    expect(find.text('宜'), findsOneWidget);
    expect(find.text('忌'), findsOneWidget);
  });
}
