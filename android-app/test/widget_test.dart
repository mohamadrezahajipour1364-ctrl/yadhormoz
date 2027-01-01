import 'package:flutter_test/flutter_test.dart';
import 'package:yadhormoz_mobile/main.dart';

void main() {
  testWidgets('Yad Hormoz app displays its title', (tester) async {
    await tester.pumpWidget(const YadHormozApp());
    expect(find.text('یاد هرمز'), findsOneWidget);
  });
}
