import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflect_app/main.dart' as app;

void main() {
  testWidgets('Приложение запускается и открывает карту', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: app.ReflectDemo()));
    expect(find.text('Начните работу с Reflect'), findsOneWidget);
    await tester.tap(find.text('Открыть карту'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Уточните позицию'), findsOneWidget);
    expect(find.text('Открыть камеру'), findsOneWidget);
    expect(find.text('Загрузить фото'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
