import 'package:flutter_test/flutter_test.dart';
import 'package:welcome_app/main.dart';

void main() {
  testWidgets('welcome screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const WelcomeApp());
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });
}
