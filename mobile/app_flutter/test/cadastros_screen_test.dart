import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_proy/screens/cadastro_cliente_screen.dart';
import 'package:ocr_proy/screens/cadastro_funcionario_screen.dart';
import 'package:ocr_proy/screens/meu_perfil_screen.dart';

void main() {
  setUp(() {});

  testWidgets('MeuPerfilScreen renders personal and workshop sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: MeuPerfilScreen()));

    expect(find.text('Dados pessoais'), findsOneWidget);
    expect(find.text('Dados do ateliê'), findsOneWidget);
    expect(find.text('Salvar alterações'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('profileName')), '');
    await tester.tap(find.text('Salvar alterações'));
    await tester.pump();

    expect(find.text('Informe o nome completo.'), findsOneWidget);
  });

  testWidgets('CadastroClienteScreen switches Pessoa jurídica fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: CadastroClienteScreen()));

    expect(find.text('Nome completo'), findsOneWidget);
    await tester.tap(find.text('Pessoa jurídica'));
    await tester.pumpAndSettle();

    expect(find.text('Razão social'), findsOneWidget);
    expect(find.text('Nome fantasia'), findsOneWidget);
    expect(find.text('CNPJ'), findsOneWidget);
  });

  testWidgets('CadastroClienteScreen validates CPF digits', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: CadastroClienteScreen()));

    await tester.enterText(
      find.byKey(const ValueKey('clientName')),
      'Cliente teste',
    );
    await tester.enterText(find.byKey(const ValueKey('clientDocument')), '123');
    await tester.enterText(
      find.byKey(const ValueKey('clientPhone')),
      '34999990000',
    );
    await tester.scrollUntilVisible(
      find.text('Salvar cliente'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Salvar cliente'));
    await tester.pump();

    expect(find.text('CPF deve conter 11 dígitos.'), findsOneWidget);
  });

  testWidgets('CadastroFuncionarioScreen supports multiple specialties', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: CadastroFuncionarioScreen()),
    );

    expect(find.text('Dados pessoais'), findsOneWidget);
    expect(find.text('Informações profissionais'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('specialty:Costureiro(a)')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('specialty:Costureiro(a)')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('specialty:Acabamento')));
    await tester.pump();

    expect(
      tester
          .widget<FilterChip>(
            find.byKey(const ValueKey('specialty:Acabamento')),
          )
          .selected,
      isTrue,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('customSpecialty')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const ValueKey('customSpecialty')),
      'Bordador(a)',
    );
    await tester.tap(find.byTooltip('Adicionar especialidade'));
    await tester.pump();

    expect(find.text('Bordador(a)'), findsOneWidget);
  });

  testWidgets('CadastroFuncionarioScreen validates employee phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: CadastroFuncionarioScreen()),
    );

    await tester.enterText(
      find.byKey(const ValueKey('employeeName')),
      'Funcionário teste',
    );
    await tester.enterText(find.byKey(const ValueKey('employeePhone')), '123');
    await tester.scrollUntilVisible(
      find.text('Salvar funcionário'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Salvar funcionário'));
    await tester.pump();

    expect(find.text('Informe um telefone válido.'), findsOneWidget);
  });
}
