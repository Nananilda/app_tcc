import 'package:app_tcc/screens/dashboard/dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'apoio/app_de_teste.dart';
import 'apoio/servidor_falso.dart';

/// O app inteiro rodando com o servidor simulado: login, painel (central de
/// módulos), navegação com a trilha "Painel / Grupo / Página", Configurações
/// pessoais e gestão de usuários — como no sistema web (revisão 4.0).
void main() {
  setUpAll(carregarFontesDoApp);

  /// Vai direto a um endereço do app (como abrir o link no navegador).
  Future<void> irPara(WidgetTester tester, String rota) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(rota);
    await tester.pumpAndSettle();
  }

  group('Login', () {
    testWidgets('mostra a marca, o formulário, o servidor e a versão', (
      tester,
    ) async {
      await abrirApp(tester);
      expect(find.text('Entrar no ÁKRON'), findsOneWidget);
      expect(find.text('Acompanhe os seus estoques.'), findsOneWidget);
      expect(find.text('Usuário'), findsOneWidget);
      expect(find.text('Senha'), findsOneWidget);
      expect(
        find.text('Visão de ponta a ponta para sua operação'),
        findsOneWidget,
      );
      expect(
        find.text('Acesso restrito a usuários autorizados.'),
        findsOneWidget,
      );
      expect(find.text('Servidor'), findsOneWidget);
      expect(find.textContaining('Conectado a'), findsOneWidget);
      expect(find.text('Versão 3.1'), findsOneWidget);
      // O botão de tema saiu do login (agora fica em Configurações pessoais).
      expect(find.byTooltip('Mudar para o tema escuro'), findsNothing);
    });

    testWidgets('o "?" abre e fecha a explicação do sistema', (tester) async {
      await abrirApp(tester);
      await tester.tap(find.bySemanticsLabel('Sobre o ÁKRON'));
      await tester.pumpAndSettle();
      expect(find.text('Conheça o ÁKRON'), findsOneWidget);
      await tester.tap(find.text('Fechar explicação'));
      await tester.pumpAndSettle();
      expect(find.text('Conheça o ÁKRON'), findsNothing);
    });

    testWidgets('campos vazios, senha errada e conta inativa', (tester) async {
      await abrirApp(tester);
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();
      expect(find.text('Preencha todos os campos.'), findsOneWidget);

      await entrar(tester, 'admin', senha: 'errada');
      expect(find.text('Login ou senha inválidos.'), findsOneWidget);

      await entrar(tester, 'joao.silva');
      expect(find.textContaining('Conta inativa'), findsOneWidget);
    });
  });

  group('Painel', () {
    testWidgets('administrador: indicadores, módulos e alertas recentes', (
      tester,
    ) async {
      await abrirApp(tester);
      await entrar(tester, 'admin');

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('Painel do ÁKRON'), findsOneWidget);
      expect(
        find.textContaining(', ADMIN'),
        findsOneWidget,
        reason: 'saudação com o primeiro nome',
      );
      for (final indicador in [
        'Alertas ativos',
        'Estoques com irregularidade',
        'Falhas de comunicação',
        'Sensores online',
        'Estoques cadastrados',
      ]) {
        expect(find.text(indicador), findsOneWidget);
      }
      expect(find.textContaining('Última leitura recebida'), findsOneWidget);
      for (final grupo in ['MONITORAMENTO', 'GESTÃO', 'PESSOAL']) {
        expect(find.text(grupo), findsOneWidget);
      }
      for (final modulo in [
        'Gráficos de sensores',
        'Relatórios',
        'Consulta de sensores',
        'Gestão de estoques',
        'Gestão de sensores',
        'Gestão de usuários',
        'Configurações pessoais',
        'Alertas recentes',
      ]) {
        expect(find.text(modulo), findsOneWidget, reason: modulo);
      }
      expect(
        find.text('Temperatura acima do limite crítico de 35 °C'),
        findsOneWidget,
      );
      expect(
        find.text('Admin de Testes'),
        findsOneWidget,
        reason: 'conta no cabeçalho',
      );
    });

    testWidgets('usuário comum não vê a gestão de sensores e de usuários', (
      tester,
    ) async {
      await abrirApp(tester);
      await entrar(tester, 'maria.souza');
      expect(find.text('Gestão de estoques'), findsOneWidget);
      expect(find.text('Gestão de sensores'), findsNothing);
      expect(find.text('Gestão de usuários'), findsNothing);

      // Endereço de administrador digitado à mão volta ao painel.
      await irPara(tester, '/usuarios');
      expect(find.byType(DashboardScreen), findsOneWidget);
      await irPara(tester, '/sensores/gestao');
      expect(find.text('Consulta de sensores'), findsWidgets);
    });

    testWidgets('filtro de estoque consulta o painel daquele estoque', (
      tester,
    ) async {
      final app = await abrirApp(tester);
      await entrar(tester, 'admin');
      await tester.tap(find.text('Todos os autorizados'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Depósito Vazio').last);
      await tester.pumpAndSettle();
      expect(
        app.servidor.chamadasA('dashboard.php').last.query['estoque_id'],
        '2',
      );
    });
  });

  group('Navegação', () {
    testWidgets('módulo abre com a trilha; Voltar e "Painel" retornam', (
      tester,
    ) async {
      await abrirApp(tester);
      await entrar(tester, 'admin');

      await tocar(tester, find.text('Relatórios'));
      expect(
        find.text('Monitoramento'),
        findsOneWidget,
        reason: 'grupo na trilha',
      );
      expect(
        find.text(
          'Analise o período e exporte todos os registros dos estoques autorizados.',
        ),
        findsOneWidget,
      );

      await tocar(tester, find.text('Voltar'));
      expect(find.byType(DashboardScreen), findsOneWidget);

      await tocar(tester, find.text('Gestão de estoques'));
      expect(find.text('Gestão'), findsOneWidget);
      await tocar(tester, find.text('Painel'));
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('Sair volta ao login com o aviso', (tester) async {
      await abrirApp(tester);
      await entrar(tester, 'admin');
      await tester.tap(find.text('Sair'));
      await tester.pumpAndSettle();
      expect(find.text('Entrar no ÁKRON'), findsOneWidget);
      expect(find.text('Você saiu do sistema.'), findsOneWidget);
    });

    testWidgets('sessão expirada volta ao login com o motivo', (tester) async {
      final app = await abrirApp(tester);
      await entrar(tester, 'admin');
      app.servidor.sessaoExpirada = true;
      await tocar(tester, find.text('Gestão de estoques'));
      expect(find.text('Entrar no ÁKRON'), findsOneWidget);
      expect(find.textContaining('Sessão expirada'), findsOneWidget);
    });
  });

  group('Configurações pessoais', () {
    testWidgets('perfil, aparência, segurança e acessos', (tester) async {
      final app = await abrirApp(tester);
      await entrar(tester, 'admin');
      await tocar(tester, find.text('Configurações pessoais'));

      for (final secao in ['Perfil', 'Aparência', 'Segurança', 'Acessos']) {
        expect(find.text(secao), findsWidgets);
      }
      expect(find.text('Alterar foto'), findsOneWidget);
      expect(
        find.text(
          'Administradores têm acesso a todos os estoques cadastrados.',
        ),
        findsOneWidget,
      );

      // Tema: aplicado e salvo na hora.
      await tocar(tester, find.bySemanticsLabel(RegExp('Tema Escuro')));
      expect(app.tema.modo, ThemeMode.dark);
      expect(app.servidor.chamadasA('conta.php').last.corpo, {
        'acao': 'tema',
        'tema': 'escuro',
      });

      // Nome: salvo pelo botão e refletido no cabeçalho.
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome completo *'),
        'Admin Renomeado',
      );
      await tocar(tester, find.text('Salvar alterações'));
      expect(find.text('Sua conta foi atualizada.'), findsOneWidget);
      expect(find.text('Admin Renomeado'), findsWidgets);
    });

    testWidgets('senha atual errada mostra o erro do servidor', (tester) async {
      await abrirApp(tester);
      await entrar(tester, 'maria.souza');
      await tocar(tester, find.text('Configurações pessoais'));
      await tocar(tester, find.text('Alterar senha'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha atual'),
        'errada',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nova senha'),
        'Nova@12345',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar nova senha'),
        'Nova@12345',
      );
      await tocar(tester, find.text('Salvar alterações'));
      expect(find.text('A senha atual não confere.'), findsOneWidget);
      expect(
        find.text(
          'Somente um administrador pode alterar os estoques autorizados.',
        ),
        findsOneWidget,
      );
    });
  });

  group('Usuários', () {
    testWidgets('lista em cartões e protege o administrador principal', (
      tester,
    ) async {
      await abrirApp(tester);
      await entrar(tester, 'admin');
      await tocar(tester, find.text('Gestão de usuários'));
      expect(find.text('Usuários'), findsWidgets);
      expect(find.text('Maria Souza'), findsOneWidget);
      expect(find.text('maria.souza · Usuário'), findsOneWidget);
      expect(find.text('Estoques: Galpão A'), findsOneWidget);
      expect(find.text('Administrador principal protegido.'), findsOneWidget);
      expect(find.text('Minha conta'), findsOneWidget);
    });

    testWidgets('cadastra com estoque autorizado e volta à lista', (
      tester,
    ) async {
      final app = await abrirApp(tester);
      await entrar(tester, 'admin');
      await tocar(tester, find.text('Gestão de usuários'));
      await tocar(tester, find.text('Cadastrar usuário'));

      // Sem preencher: o formulário aponta os campos.
      final botaoCadastrar = find.widgetWithText(
        ElevatedButton,
        'Cadastrar usuário',
      );
      await tocar(tester, botaoCadastrar);
      expect(find.text('Informe o nome completo.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome Completo *'),
        'Carlos Lima',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Login *'),
        'carlos.lima',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha *'),
        'Teste@12345',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar Senha *'),
        'Teste@12345',
      );
      await tocar(tester, find.bySemanticsLabel(RegExp('^Galpão A')));
      await tocar(tester, botaoCadastrar);

      expect(find.text('Usuário cadastrado com sucesso!'), findsOneWidget);
      expect(find.text('Carlos Lima'), findsOneWidget);
      final corpo = app.servidor
          .chamadasA('usuarios.php')
          .where((c) => c.metodo == 'POST')
          .last
          .corpo;
      expect(corpo['estoque_ids'], [1]);
    });

    testWidgets('edita e desativa com confirmação em duas etapas', (
      tester,
    ) async {
      await abrirApp(tester);
      await entrar(tester, 'admin');
      await tocar(tester, find.text('Gestão de usuários'));

      await tocar(tester, find.text('Editar').first);
      expect(find.text('Editar usuário'), findsWidgets);
      expect(find.text('Nova senha (opcional)'.toUpperCase()), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome Completo *'),
        'Maria S. Souza',
      );
      await tocar(tester, find.text('Salvar alterações'));
      expect(find.text('Usuário atualizado com sucesso!'), findsOneWidget);
      expect(find.text('Maria S. Souza'), findsOneWidget);

      await tocar(tester, find.text('Desativar').first);
      expect(find.text('Desativar usuário'), findsWidgets);
      await tocar(
        tester,
        find.widgetWithText(FilledButton, 'Desativar usuário'),
      );
      expect(
        find.textContaining('O acesso ao sistema será bloqueado'),
        findsOneWidget,
      );
      await tocar(tester, find.text('Confirmar desativação'));
      expect(
        find.text('Usuário desativado. O histórico foi preservado.'),
        findsOneWidget,
      );
      // Maria agora está inativa (além do João, que já era).
      expect(find.text('Inativo'), findsNWidgets(2));
    });
  });

  group('Celular', () {
    for (final escuro in [false, true]) {
      testWidgets(
        'painel, configurações e usuários cabem na tela (${escuro ? 'escuro' : 'claro'})',
        (tester) async {
          await abrirApp(
            tester,
            tamanho: const Size(390, 844),
            sistema: escuro ? Brightness.dark : Brightness.light,
          );
          expect(find.text('Entrar no ÁKRON'), findsOneWidget);
          await entrar(tester, 'admin');
          expect(find.text('Painel do ÁKRON'), findsOneWidget);
          await tocar(tester, find.text('Configurações pessoais'));
          expect(find.text('Alterar foto'), findsOneWidget);
          await irPara(tester, '/usuarios');
          expect(find.text('Cadastrar usuário'), findsOneWidget);
          await irPara(tester, '/usuarios/cadastro');
          expect(find.text('Estoques autorizados'), findsOneWidget);
          // Erros de layout (overflow) fazem o teste falhar automaticamente.
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  testWidgets('servidor simulado responde como a API real', (tester) async {
    final servidor = ServidorFalso();
    final app = await abrirApp(tester, servidor: servidor);
    expect(app.servidor.chamadasA('status.php'), isNotEmpty);
  });
}
