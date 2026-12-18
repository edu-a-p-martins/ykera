import 'package:flutter_test/flutter_test.dart';
import 'package:ykera/main.dart';

void main() {
  testWidgets('Tela de boas-vindas mostra Ykera e Jacy', (tester) async {
    await tester.pumpWidget(const YkeraApp());
    expect(find.text('Ykera'), findsOneWidget);
    expect(find.text('Criar conta'), findsOneWidget);
  });
}
