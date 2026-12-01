import 'package:app_tcc/widgets/grafico_serie.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'apoio/app_de_teste.dart';

/// Telas de dados com o servidor simulado: monitoramento, alertas (filtros,
/// atendimento e exportação), novo alerta, relatórios, sensores e estoques —
/// no computador e no celular, nos temas claro e escuro.
void main() {
  setUpAll(carregarFontesDoApp);

  Future<AppDeTeste> abrirLogado(
    WidgetTester tester, {
    String login = 'admin',
    Size tamanho = const Size(1280, 1000),
    Brightness sistema = Brightness.light,
  }) async {
    final app = await abrirApp(tester, tamanho: tamanho, sistema: sistema);
    await entrar(tester, login);
    return app;
  }

  Future<void> irPara(WidgetTester tester, String rota) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(rota);
    await tester.pumpAndSettle();
  }

  group('Monitoramento', () {
    testWidgets('leituras atuais, gráfico por tipo e histórico completo', (
      tester,
    ) async {
      final app = await abrirLogado(tester);
      await tocar(tester, find.text('Gráficos de sensores'));

      expect(find.text('Monitoramento'), findsWidgets);
      expect(find.text('Atualização a cada 15 s'), findsOneWidget);
      expect(find.text('Leituras atuais'), findsOneWidget);
      expect(find.text('Sensor Estufa'), findsWidgets);
      expect(find.text('25,5 °C'), findsOneWidget);
      // Uma seção por tipo que tem sensor (temperatura e umidade), cada uma
      // com gráfico e unidade próprios.
      expect(find.text('Temperatura (°C)'), findsOneWidget);
      expect(find.text('Umidade (%)'), findsOneWidget);
      expect(find.byType(GraficoSerie), findsNWidgets(2));
      expect(find.text('Tipos de medição exibidos'), findsOneWidget);
      expect(find.text('Histórico completo'), findsOneWidget);
      // Consulta um gráfico por tipo, com a janela padrão de 24 h.
      final tipos = app.servidor
          .chamadasA('leituras.php')
          .map((c) => c.query['sensor'])
          .toSet();
      expect(tipos, {'temperatura', 'umidade', 'qualidade_ar', 'uv'});

      // Ocultar um tipo pelo filtro e recolher/expandir os gráficos.
      await tocar(tester, find.widgetWithText(FilterChip, 'Umidade'));
      expect(find.text('Umidade (%)'), findsNothing);
      expect(find.byType(GraficoSerie), findsOneWidget);
      await tocar(tester, find.text('Recolher todos'));
      expect(find.byType(GraficoSerie), findsNothing);
      await tocar(tester, find.text('Expandir todos'));
      expect(find.byType(GraficoSerie), findsOneWidget);
    });

    testWidgets('aberto a partir de um sensor, já vem filtrado', (
      tester,
    ) async {
      final app = await abrirLogado(tester);
      await irPara(tester, '/graficos?sensor_id=1');
      expect(
        app.servidor.chamadasA('leituras.php').last.query['sensor_id'],
        '1',
      );
    });
  });

  group('Alertas', () {
    testWidgets('contagem, cartões e detalhes da ocorrência', (tester) async {
      await abrirLogado(tester);
      await tocar(tester, find.text('Alertas').first);

      expect(find.text('1'), findsWidgets);
      expect(find.text('Crítico · ativos'), findsOneWidget);
      expect(find.text('Atenção · ativos'), findsOneWidget);
      expect(find.text('Informativo · ativos'), findsOneWidget);
      expect(
        find.textContaining('alerta(s) crítico(s) ativo(s)'),
        findsOneWidget,
      );
      expect(find.text('Requer atenção imediata'), findsOneWidget);
      expect(
        find.text('Registro manual, sem leitura associada.'),
        findsOneWidget,
      );
      expect(find.textContaining('Limite ultrapassado: 35 °C'), findsOneWidget);
      expect(find.textContaining('Mostrando 1–3 de 3'), findsOneWidget);

      await tocar(tester, find.text('Detalhes da ocorrência #2'));
      expect(find.textContaining('Admin de Testes'), findsWidgets);
      expect(find.text('Resolver alerta'), findsOneWidget);
    });

    testWidgets('administrador reconhece e resolve um alerta', (tester) async {
      final app = await abrirLogado(tester);
      await tocar(tester, find.text('Alertas').first);

      await tocar(tester, find.text('Detalhes da ocorrência #1'));
      await tocar(tester, find.text('Reconhecer'));
      expect(find.text('Alerta reconhecido.'), findsOneWidget);

      await tocar(tester, find.text('Detalhes da ocorrência #1'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Observações (opcional)').first,
        'Porta fechada.',
      );
      await tocar(tester, find.text('Resolver alerta').first);
      expect(find.text('Alerta marcado como resolvido.'), findsOneWidget);
      final corpo = app.servidor
          .chamadasA('alertas.php')
          .where((c) => c.metodo == 'POST')
          .last
          .corpo;
      expect(corpo['observacoes'], 'Porta fechada.');
    });

    testWidgets('filtros e exportação usam a API', (tester) async {
      final app = await abrirLogado(tester);
      await tocar(tester, find.text('Alertas').first);

      await tester.tap(find.text('Todas as opções').at(1)); // Gravidade
      await tester.pumpAndSettle();
      await tester.tap(find.text('Crítico').last);
      await tester.pumpAndSettle();
      await tocar(tester, find.text('Filtrar'));
      expect(
        app.servidor.chamadasA('alertas.php').last.query['severidade'],
        'critico',
      );
      expect(find.textContaining('Mostrando 1–1 de 1'), findsOneWidget);

      await tocar(tester, find.text('Baixar alertas em CSV'));
      final exportacao = app.servidor.chamadasA('alertas.php').last.query;
      expect(exportacao['formato'], 'csv');
      expect(exportacao['severidade'], 'critico');
    });

    testWidgets('usuário comum consulta, mas não atende nem cria alertas', (
      tester,
    ) async {
      await abrirLogado(tester, login: 'maria.souza');
      await tocar(tester, find.text('Alertas').first);
      expect(find.text('Adicionar alerta'), findsNothing);
      await tocar(tester, find.text('Detalhes da ocorrência #1'));
      expect(find.text('Reconhecer'), findsNothing);
      expect(find.text('Resolver alerta'), findsNothing);
    });
  });

  group('Novo alerta', () {
    testWidgets('alerta manual volta à lista com a mensagem', (tester) async {
      await abrirLogado(tester);
      await tocar(tester, find.text('Alertas').first);
      await tocar(tester, find.text('Adicionar alerta'));

      expect(find.text('Adicionar alerta manualmente'), findsOneWidget);
      expect(find.text('Limites dos alertas automáticos'), findsOneWidget);
      expect(
        find.text('acima de 30 °C'),
        findsOneWidget,
        reason: 'limite do Sensor Estufa',
      );

      await tester.tap(find.text('Selecione o sensor que gerará o alerta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sensor Estufa · Galpão A').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Mensagem * (3 a 200 caracteres)'),
        'Verificar a vedação',
      );
      await tocar(tester, find.text('Criar alerta'));

      expect(find.text('Alerta criado com sucesso.'), findsOneWidget);
      expect(find.text('Verificar a vedação'), findsOneWidget);
    });

    testWidgets('leitura acima do limite gera o alerta automático', (
      tester,
    ) async {
      await abrirLogado(tester);
      await irPara(tester, '/alertas/novo');
      await tester.tap(find.text('Selecione o sensor que receberá a leitura'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sensor Estufa · Galpão A').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Valor da leitura *'),
        '36,5',
      );
      await tocar(tester, find.text('Registrar leitura'));
      expect(find.textContaining('Consulte o alerta gerado'), findsOneWidget);
    });
  });

  testWidgets('Relatórios: resumo, gráficos, histórico e alertas do período', (
    tester,
  ) async {
    final app = await abrirLogado(tester);
    await tocar(tester, find.text('Relatórios'));

    expect(find.text('Resumo estatístico'), findsOneWidget);
    expect(
      find.textContaining('2 leituras · 1 alertas · 10,0 minutos'),
      findsOneWidget,
    );
    expect(find.text('28,25'), findsOneWidget);
    expect(find.text('Temperatura no período'), findsOneWidget);
    expect(find.text('Histórico de leituras'), findsOneWidget);
    expect(find.text('Alertas no período'), findsOneWidget);
    expect(
      find.text('Registro manual'),
      findsOneWidget,
      reason: 'origem do dado',
    );
    expect(
      app.servidor.chamadasA('relatorio.php').first.query['por_pagina'],
      '25',
    );

    await tocar(tester, find.text('Baixar PDF'));
    expect(
      app.servidor.chamadasA('relatorio.php').last.query['formato'],
      'pdf',
    );
  });

  group('Sensores', () {
    testWidgets('consulta com última leitura e detalhes do sensor', (
      tester,
    ) async {
      await abrirLogado(tester, login: 'maria.souza');
      await tocar(tester, find.text('Consulta de sensores'));

      expect(find.text('Última leitura'), findsOneWidget);
      expect(find.text('25,5 °C'), findsOneWidget);
      expect(
        find.text('Cadastrar sensor'),
        findsNothing,
        reason: 'consulta é só leitura',
      );
      expect(find.text('Editar'), findsNothing);

      await tocar(tester, find.text('Detalhes').first);
      expect(find.text('Identificação'), findsOneWidget);
      expect(find.text('Comunicação'), findsOneWidget);
      expect(find.text('Limites ambientais'), findsOneWidget);
      expect(find.text('Superior: 35 °C'), findsOneWidget);
      expect(find.text('Histórico ambiental'), findsOneWidget);
      expect(find.text('Leituras registradas'), findsOneWidget);
      expect(find.text('Editar sensor'), findsNothing);
    });

    testWidgets('gestão: cadastra sensor com validação e volta à lista', (
      tester,
    ) async {
      final app = await abrirLogado(tester);
      await tocar(tester, find.text('Gestão de sensores'));
      await tocar(tester, find.text('Cadastrar sensor'));
      expect(find.text('Limites ambientais'), findsOneWidget);

      await tocar(tester, find.text('Salvar sensor'));
      expect(find.text('Selecione o tipo do sensor.'), findsOneWidget);
      expect(find.text('Selecione o estoque do sensor.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome *'),
        'Sensor UV Doca',
      );
      await tester.tap(find.text('Selecione o tipo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('UV (índice)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selecione o estoque'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galpão A').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Atenção superior'),
        '6',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Crítico superior'),
        '8',
      );
      await tocar(tester, find.text('Salvar sensor'));

      expect(find.text('Sensor cadastrado com sucesso!'), findsOneWidget);
      expect(find.text('Sensor UV Doca'), findsOneWidget);
      final corpo = app.servidor
          .chamadasA('sensores.php')
          .where((c) => c.metodo == 'POST')
          .last
          .corpo;
      expect(corpo['tipo'], 'uv');
      expect(corpo['limite_atencao_max'], 6);
    });

    testWidgets('gestão: desativa com confirmação em duas etapas', (
      tester,
    ) async {
      final app = await abrirLogado(tester);
      await irPara(tester, '/sensores/gestao');
      await tocar(tester, find.text('Desativar').first);
      await tocar(
        tester,
        find.widgetWithText(OutlinedButton, 'Desativar sensor'),
      );
      expect(
        find.textContaining('O recebimento de dados será interrompido'),
        findsOneWidget,
      );
      await tocar(tester, find.text('Confirmar desativação'));
      expect(find.text('Status do sensor atualizado.'), findsOneWidget);
      expect(
        app.servidor
            .chamadasA('sensores.php')
            .where((c) => c.metodo == 'POST')
            .last
            .corpo['novo_status'],
        'inativo',
      );
    });
  });

  group('Estoques', () {
    testWidgets('cartões com os três estados e detalhes do estoque', (
      tester,
    ) async {
      await abrirLogado(tester);
      await tocar(tester, find.text('Gestão de estoques'));

      expect(find.text('Galpão A'), findsOneWidget);
      expect(find.text('Condição ambiental'), findsNWidgets(2));
      expect(find.text('Comunicação parcial'), findsOneWidget);
      expect(
        find.text('Nenhum sensor cadastrado neste estoque.'),
        findsOneWidget,
      );

      await tocar(tester, find.text('Ver detalhes').first);
      expect(find.text('Estado do estoque'), findsOneWidget);
      expect(find.text('Sensores e leituras atuais'), findsOneWidget);
      expect(find.text('Sensores do estoque'), findsOneWidget);
      expect(find.text('Histórico ambiental'), findsOneWidget);
    });

    testWidgets('edita e volta aos detalhes com a mensagem', (tester) async {
      await abrirLogado(tester);
      await irPara(tester, '/estoques/1');
      await tocar(tester, find.text('Editar estoque'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome *'),
        'Galpão Principal',
      );
      await tocar(tester, find.text('Salvar estoque'));
      expect(find.text('Estoque salvo com sucesso.'), findsOneWidget);
      expect(find.text('Galpão Principal'), findsWidgets);
    });
  });

  group('Celular e tema escuro', () {
    for (final (largura, escuro) in [
      (390.0, false),
      (390.0, true),
      (1280.0, true),
    ]) {
      testWidgets(
        'telas de dados sem estouro (${largura.toInt()} px, ${escuro ? 'escuro' : 'claro'})',
        (tester) async {
          await abrirLogado(
            tester,
            tamanho: Size(largura, largura < 500 ? 844 : 1000),
            sistema: escuro ? Brightness.dark : Brightness.light,
          );
          for (final rota in [
            '/graficos',
            '/alertas',
            '/alertas/novo',
            '/relatorios',
            '/sensores/gestao',
            '/sensores/1',
            '/sensores/1/editar',
            '/estoques',
            '/estoques/1',
            '/estoques/1/editar',
          ]) {
            await irPara(tester, rota);
            expect(tester.takeException(), isNull, reason: rota);
          }
        },
      );
    }
  });
}
