import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_royale/main.dart';

void main() {
  testWidgets('App launches', (WidgetTester tester) async {
    await tester.pumpWidget(const LudoRoyaleApp(firebaseReady: false));
    // Splash screen shows first with the logo
    expect(find.text('LUDO\nROYALE'), findsOneWidget);
  });
}
