import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vendaview/screens/login_screen.dart';
import 'package:vendaview/services/auth_service.dart';

void main() {
  test('app começa sem ninguém logado (visitante)', () {
    expect(AuthService().logado, isFalse);
  });

  testWidgets('login valida campos vazios', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pump();

    expect(find.text('Digite o e-mail da sua loja'), findsOneWidget);
    expect(find.text('Digite a senha da sua loja'), findsOneWidget);
  });

  testWidgets('não existe mais acesso de demonstração', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(find.textContaining('demonstração'), findsNothing);
  });
}
