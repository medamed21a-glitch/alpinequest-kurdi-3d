import 'package:alpinequest_kurdi_3d/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Sorani app starts', (tester) async {
    await tester.pumpWidget(const AlpineKurdiApp());
    expect(find.text('AlpineQuest Kurdî 3D'), findsWidgets);
  });
}
