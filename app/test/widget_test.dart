import 'package:flutter_test/flutter_test.dart';

import 'package:reflect_app/main.dart' as app;

void main() {
  testWidgets('Приложение запускается без ошибок', (tester) async {
    app.main();
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
