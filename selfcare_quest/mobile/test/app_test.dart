import 'package:flutter_test/flutter_test.dart';
import 'package:selfcare_quest/app/selfcare_quest_app.dart';

void main() {
  testWidgets('shows the Selfcare Quest landing page', (tester) async {
    await tester.pumpWidget(const SelfcareQuestApp());

    expect(find.text('Selfcare Quest'), findsOneWidget);
    expect(find.text('Small steps, meaningful care.'), findsOneWidget);
  });
}
