import 'dart:convert';

import 'package:app_tcc/config/api_config.dart';
import 'package:app_tcc/models/alerta.dart';
import 'package:app_tcc/models/filtros.dart';
import 'package:app_tcc/models/sensor.dart';
import 'package:app_tcc/models/usuario.dart';
import 'package:app_tcc/services/api_service.dart';
import 'package:app_tcc/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio/servidor_falso.dart';

/// Regras do AppState com o servidor simulado (mesmo formato da API real).
void main() {
  late ServidorFalso servidor;
  late AppState app;

  setUp(() {
    ApiConfig.definirParaTeste('http://servidor-de-teste/akron/api');
    servidor = ServidorFalso();
    app = AppState(api: ApiService(client: servidor.cliente));
  });

  /// Última chamada POST a um endpoint (depois de salvar, o app recarrega com GET).
  Requisicao ultimoPost(String arquivo) =>
      servidor.chamadasA(arquivo).where((c) => c.metodo == 'POST').last;

  Future<void> entrarComo(String login) async {
    final r = await app.login(login, ServidorFalso.senhaDeTeste);
    expect(r.erros, isEmpty);
  }

  group('sessão', () {
    test(
      'login guarda o usuário e envia o token nas chamadas seguintes',
      () async {
        await entrarComo('admin');
        expect(app.estaLogado, isTrue);
        expect(app.ehAdmin, isTrue);
        expect(app.usuarioLogado!.administradorPrincipal, isTrue);

        await app.carregarEstoques();
        final chamada = servidor.chamadasA('estoques.php').last;
        expect(
          chamada.cabecalhos['Authorization'],
          'Bearer ${ServidorFalso.token}',
        );
      },
    );

    test('senha errada, conta inativa e campos vazios', () async {
      expect((await app.login('admin', 'errada')).erros, [
        'Login ou senha inválidos.',
      ]);
      expect(
        (await app.login(
          'joao.silva',
          ServidorFalso.senhaDeTeste,
        )).erros.single,
        contains('inativa'),
      );
      expect((await app.login('', '')).erros, ['Preencha todos os campos.']);
      expect(app.estaLogado, isFalse);
    });

    test('servidor fora do ar vira mensagem amigável', () async {
      servidor.semConexao = true;
      final r = await app.login('admin', ServidorFalso.senhaDeTeste);
      expect(r.erros.single, contains('Não foi possível conectar ao servidor'));
      final status = await app.verificarServidor();
      expect(status.conectado, isFalse);
    });

    test('sessão expirada (401) volta ao login com aviso', () async {
      await entrarComo('admin');
      servidor.sessaoExpirada = true;
      final r = await app.carregarEstoques();
      expect(r.temErro, isTrue);
      expect(app.estaLogado, isFalse);
      expect(app.avisoLogin, contains('Sessão expirada'));
    });

    test('sair encerra a sessão e informa o motivo', () async {
      await entrarComo('admin');
      await app.logout();
      expect(app.estaLogado, isFalse);
      expect(app.avisoLogin, 'Você saiu do sistema.');
      expect(servidor.chamadasA('logout.php'), isNotEmpty);
    });

    test('o tema salvo na conta é aplicado no login', () async {
      String? temaAplicado;
      app.aoCarregarTemaDaConta = (t) => temaAplicado = t;
      servidor.usuarios['admin']!['tema'] = 'escuro';
      await entrarComo('admin');
      expect(temaAplicado, 'escuro');
    });

    test('mensagem de sucesso entre telas é entregue uma única vez', () {
      app.definirMensagem('Sensor salvo.');
      expect(app.consumirMensagem(), 'Sensor salvo.');
      expect(app.consumirMensagem(), isNull);
    });
  });

  group('permissões', () {
    test(
      'usuário comum recebe "Acesso negado" sem chamar a API de gestão',
      () async {
        await entrarComo('maria.souza');
        expect(app.ehAdmin, isFalse);
        bool gestao(Requisicao c) =>
            c.metodo == 'POST' && c.arquivo != 'login.php' ||
            c.arquivo == 'usuarios.php';
        final antes = servidor.requisicoes.where(gestao).length;
        for (final r in [
          await app.salvarEstoque(nome: 'Novo estoque'),
          await app.desativarEstoque(1),
          await app.definirStatusSensor(1, ativo: false),
          await app.reconhecerAlerta(1),
          await app.resolverAlerta(1),
          await app.carregarUsuarios(),
        ]) {
          expect(r.erros, ['Acesso negado.']);
        }
        expect(servidor.requisicoes.where(gestao).length, antes);
      },
    );

    test('administrador não desativa a própria conta', () async {
      await entrarComo('admin');
      final r = await app.desativarUsuario(1);
      expect(r.erros.single, contains('própria conta'));
    });
  });

  group('estoques e sensores', () {
    setUp(() => entrarComo('admin'));

    test('cadastra, edita e desativa estoque', () async {
      var r = await app.salvarEstoque(nome: 'Câmara 2', localizacao: 'Bloco B');
      expect(r.mensagem, 'Estoque salvo com sucesso.');
      expect(app.estoques.map((e) => e.nome), contains('Câmara 2'));

      r = await app.salvarEstoque(id: 1, nome: 'Galpão Principal', ativo: true);
      expect(r.erros, isEmpty);
      expect(ultimoPost('estoques.php').corpo['acao'], 'atualizar');

      r = await app.desativarEstoque(1);
      expect(r.erros, isEmpty);
      expect(ultimoPost('estoques.php').corpo['confirmacao'], 'desativar');
      expect(app.estoques.firstWhere((e) => e.id == 1).ativo, isFalse);

      expect(
        (await app.salvarEstoque(nome: 'ab')).erros.single,
        contains('3 caracteres'),
      );
      expect((await app.buscarEstoque(99)).ok, isFalse);
    });

    test('cadastra sensor com limites e valida antes de enviar', () async {
      await app.carregarEstoques();
      final estoque = app.estoques.first;
      var r = await app.salvarSensor(
        nome: 'Sensor Novo',
        tipo: TipoSensor.umidade,
        estoque: estoque,
        localizacao: '',
        status: StatusSensor.ativo,
        intervaloComunicacao: 600,
        limites: const LimitesDoSensor(atencaoMin: 35, atencaoMax: 80),
      );
      expect(r.mensagem, 'Sensor cadastrado com sucesso!');
      final corpo = ultimoPost('sensores.php').corpo;
      expect(corpo['estoque_id'], estoque.id);
      expect(corpo['limite_atencao_min'], 35);
      expect(
        corpo.containsKey('limite_critico_max'),
        isTrue,
        reason: 'nulo limpa o limite',
      );

      final antes = servidor.requisicoes.length;
      r = await app.salvarSensor(
        nome: 'x',
        tipo: null,
        estoque: null,
        localizacao: '',
        status: StatusSensor.ativo,
        intervaloComunicacao: 0,
        limites: const LimitesDoSensor(atencaoMax: 50, criticoMax: 40),
      );
      expect(r.erros.length, 5);
      expect(servidor.requisicoes.length, antes);
    });

    test('busca sensor por id e altera a situação', () async {
      final s = (await app.buscarSensor(1)).dados!;
      expect(s.nome, 'Sensor Estufa');
      expect(s.limites.criticoMax, 35);
      expect((await app.definirStatusSensor(1, ativo: false)).erros, isEmpty);
      expect(ultimoPost('sensores.php').corpo['novo_status'], 'inativo');
      expect((await app.buscarSensor(42)).erro, contains('inexistente'));
    });
  });

  group('alertas', () {
    setUp(() => entrarComo('admin'));

    test('consulta com filtros combinados e paginação', () async {
      final p = (await app.consultarAlertas(
        filtro: FiltroAlertas(
          estoqueId: 1,
          severidade: Severidade.critico,
          status: StatusAlerta.pendente,
          dataInicial: DateTime(2026, 10, 1),
          dataFinal: DateTime(2026, 10, 9),
        ),
        porPagina: 25,
      )).dados!;
      final q = servidor.chamadasA('alertas.php').last.query;
      expect(q['severidade'], 'critico');
      expect(q['status'], 'pendente');
      expect(q['data_inicial'], '2026-10-01');
      expect(q['data_final'], '2026-10-09');
      expect(q['por_pagina'], '25');
      expect(p.alertas.single.id, 1);
      expect(p.contagem[Severidade.critico], 1);
    });

    test('reconhece, resolve com observações e cria alerta manual', () async {
      expect((await app.reconhecerAlerta(1)).mensagem, 'Alerta reconhecido.');
      final r = await app.resolverAlerta(1, observacoes: '  Porta fechada.  ');
      expect(r.erros, isEmpty);
      expect(ultimoPost('alertas.php').corpo['observacoes'], 'Porta fechada.');

      final sensor = (await app.buscarSensor(1)).dados!;
      final criado = await app.criarAlerta(
        sensor: sensor,
        severidade: Severidade.info,
        mensagem: 'Manutenção amanhã',
      );
      expect(criado.mensagem, 'Alerta criado com sucesso.');
      expect(ultimoPost('alertas.php').corpo.containsKey('valor'), isFalse);

      final invalido = await app.criarAlerta(
        sensor: null,
        severidade: null,
        mensagem: 'x',
      );
      expect(invalido.erros.length, 3);
    });

    test('leitura acima do limite avisa sobre o alerta gerado', () async {
      final sensor = (await app.buscarSensor(1)).dados!;
      final r = await app.registrarLeitura(sensor: sensor, valor: '36,5');
      expect(
        r.mensagem,
        contains('Consulte o alerta gerado na listagem de alertas.'),
      );
      final normal = await app.registrarLeitura(sensor: sensor, valor: '20');
      expect(normal.mensagem, 'Leitura registrada.');
      expect(
        (await app.registrarLeitura(sensor: sensor, valor: ' ')).erros,
        isNotEmpty,
      );
    });

    test('exporta CSV e PDF com todos os alertas do filtro', () async {
      final csv = (await app.exportarAlertas(
        'csv',
        const FiltroAlertas(estoqueId: 1),
      )).dados!;
      expect(utf8.decode(csv), contains('Temperatura acima do limite'));
      expect(servidor.chamadasA('alertas.php').last.query['formato'], 'csv');
      final pdf = (await app.exportarAlertas(
        'pdf',
        const FiltroAlertas(),
      )).dados!;
      expect(utf8.decode(pdf), startsWith('%PDF'));
    });
  });

  group('leituras e relatório', () {
    setUp(() => entrarComo('admin'));

    test('série usa `pontos` por sensor, lacunas, atuais e janela', () async {
      final s = (await app.carregarLeituras(
        TipoSensor.temperatura,
        horas: 48,
      )).dados!;
      expect(s.pontos.length, 12);
      expect(s.porSensor.keys, [1]);
      expect(s.lacunas.single.segundos, 3600);
      expect(s.atuais.single.nome, 'Sensor Estufa');
      expect(s.janelaInicio, isNotNull);
      expect(servidor.chamadasA('leituras.php').last.query['horas'], '48');
    });

    test(
      'com datas, a consulta usa o período e não a janela de horas',
      () async {
        await app.carregarLeituras(
          TipoSensor.temperatura,
          dataIni: DateTime(2026, 10, 1),
          dataFim: DateTime(2026, 10, 9),
        );
        final q = servidor.chamadasA('leituras.php').last.query;
        expect(q['data_ini'], '2026-10-01');
        expect(q['data_fim'], '2026-10-09');
        expect(q.containsKey('horas'), isFalse);
      },
    );

    test(
      'relatório paginado traz resumo e alertas; exportação completa',
      () async {
        final filtro = FiltroRelatorio(
          inicio: DateTime(2026, 10, 2),
          fim: DateTime(2026, 10, 9),
          tipo: TipoSensor.temperatura,
          estoqueId: 1,
        );
        final r = (await app.carregarRelatorio(
          filtro,
          pagina: 2,
          porPagina: 50,
        )).dados!;
        final q = servidor.chamadasA('relatorio.php').last.query;
        expect(q['sensor'], 'temperatura');
        expect(q['pagina'], '2');
        expect(q['por_pagina'], '50');
        expect(r.resumo.single.media, 28.25);
        expect(r.alertas, isNotEmpty);
        expect(r.leituras.last.situacao, 'atencao');

        final pdf = (await app.exportarRelatorio('pdf', filtro)).dados!;
        expect(utf8.decode(pdf), startsWith('%PDF'));
      },
    );
  });

  group('usuários', () {
    setUp(() => entrarComo('admin'));

    test('cadastra com estoques autorizados, edita e desativa', () async {
      var r = await app.cadastrarUsuario(
        nome: 'Carlos Lima',
        login: 'carlos.lima',
        senha: 'Teste@12345',
        confirmar: 'Teste@12345',
        tipo: TipoUsuario.usuario,
        status: StatusConta.ativo,
        estoqueIds: [1, 2],
      );
      expect(r.erros, isEmpty);
      expect(ultimoPost('usuarios.php').corpo['estoque_ids'], [1, 2]);
      final carlos = app.usuarios.firstWhere((u) => u.login == 'carlos.lima');
      expect(carlos.estoqueIds, [1, 2]);

      r = await app.atualizarUsuario(
        id: carlos.id,
        nome: 'Carlos A. Lima',
        login: 'carlos.lima',
        tipo: TipoUsuario.usuario,
        status: StatusConta.ativo,
      );
      expect(r.erros, isEmpty);
      expect(
        ultimoPost('usuarios.php').corpo.containsKey('estoque_ids'),
        isFalse,
        reason: 'nulo preserva os vínculos',
      );

      r = await app.desativarUsuario(carlos.id);
      expect(r.erros, isEmpty);
      expect(app.usuarios.firstWhere((u) => u.id == carlos.id).ativo, isFalse);
    });

    test('erros de validação do servidor aparecem como lista', () async {
      final r = await app.cadastrarUsuario(
        nome: 'ab',
        login: 'admin',
        senha: 'a',
        confirmar: 'b',
        tipo: TipoUsuario.usuario,
        status: StatusConta.ativo,
      );
      expect(r.erros, hasLength(3));
    });

    test('editar a própria conta atualiza o cabeçalho', () async {
      await app.atualizarUsuario(
        id: 1,
        nome: 'Admin Renomeado',
        login: 'admin',
        tipo: TipoUsuario.admin,
        status: StatusConta.ativo,
      );
      expect(app.usuarioLogado!.nome, 'Admin Renomeado');
    });
  });

  group('Configurações pessoais', () {
    setUp(() => entrarComo('maria.souza'));

    test('salva nome e foto numa única gravação (multipart)', () async {
      final r = await app.salvarConta(
        nome: 'Maria S. Souza',
        foto: [1, 2, 3],
        nomeArquivoFoto: 'eu.png',
      );
      expect(r.mensagem, 'Sua conta foi atualizada.');
      final chamada = ultimoPost('conta.php');
      expect(chamada.corpo['multipart'], isTrue);
      expect(chamada.corpo['nome'], 'Maria S. Souza');
      expect(app.usuarioLogado!.nome, 'Maria S. Souza');
      expect(app.fotoPerfil, isNotNull);

      expect(
        (await app.salvarConta(
          nome: 'Maria S. Souza',
          removerFoto: true,
        )).erros,
        isEmpty,
      );
      expect(app.fotoPerfil, isNull);
    });

    test(
      'erros por campo do servidor (objeto) viram mensagens legíveis',
      () async {
        final r = await app.salvarConta(
          nome: 'Maria Souza',
          senhaAtual: 'errada',
          senha: 'Nova@12345',
          confirmarSenha: 'Nova@12345',
        );
        expect(r.erros, ['A senha atual não confere.']);
      },
    );

    test('validações locais antes de enviar', () async {
      final r = await app.salvarConta(
        nome: 'Ma',
        senha: 'Nova@12345',
        confirmarSenha: 'Outra@12345',
      );
      expect(r.erros, [
        'Informe seu nome completo.',
        'Informe a senha atual.',
        'As senhas não coincidem.',
      ]);
    });

    test('tema é salvo na conta', () async {
      expect((await app.salvarTemaDaConta('claro')).erros, isEmpty);
      expect(ultimoPost('conta.php').corpo, {'acao': 'tema', 'tema': 'claro'});
      expect(app.usuarioLogado!.tema, 'claro');
    });
  });
}
