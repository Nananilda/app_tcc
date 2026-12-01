// Integração com o sistema web DE VERDADE (PHP + MySQL), usando o mesmo
// AppState das telas. Fica desligado por padrão; para rodar, aponte para a API
// de um banco de TESTES (os testes cadastram registros):
//
//   flutter test test/integracao_api_real_test.dart \
//     --dart-define=AKRON_API_REAL=http://127.0.0.1:8001/api \
//     --dart-define=AKRON_ADMIN_SENHA=Admin@123
//
// Requer a conta `admin` do schema.sql e sensores com estoque ativo.
import 'dart:convert';

import 'package:app_tcc/config/api_config.dart';
import 'package:app_tcc/models/alerta.dart';
import 'package:app_tcc/models/filtros.dart';
import 'package:app_tcc/models/sensor.dart';
import 'package:app_tcc/models/usuario.dart';
import 'package:app_tcc/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

const _api = String.fromEnvironment('AKRON_API_REAL');
const _senhaAdmin = String.fromEnvironment(
  'AKRON_ADMIN_SENHA',
  defaultValue: 'Admin@123',
);

// PNG 8x8 válido (foto de perfil).
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAFElEQVR4nGP0z25lwAaYsIoOWgkA/YwBT1ll8EEAAAAASUVORK5CYII=',
);

void main() {
  final semServidor = _api.isEmpty
      ? 'defina --dart-define=AKRON_API_REAL=http://.../api para rodar'
      : null;
  final sufixo = DateTime.now().millisecondsSinceEpoch.toString().substring(6);

  group('API real', skip: semServidor, () {
    late AppState app;

    setUpAll(() async {
      ApiConfig.definirParaTeste(_api);
      app = AppState();
      final r = await app.login('admin', _senhaAdmin);
      expect(r.erros, isEmpty, reason: 'login do admin');
    });

    test('servidor, painel e conta', () async {
      expect((await app.verificarServidor()).conectado, isTrue);
      final resumo = await app.carregarResumo();
      expect(resumo.erro, isNull);
      final conta = await app.carregarConta();
      expect(conta.dados?.login, 'admin');
    });

    test('estoque, sensor, leitura, alerta automático e atendimento', () async {
      final nomeEstoque = 'App $sufixo';
      var r = await app.salvarEstoque(
        nome: nomeEstoque,
        localizacao: 'Teste',
        descricao: 'Criado pelo app',
      );
      expect(r.erros, isEmpty);
      final estoque = app.estoques.firstWhere((e) => e.nome == nomeEstoque);
      expect((await app.buscarEstoque(estoque.id)).dados?.nome, nomeEstoque);

      r = await app.salvarSensor(
        nome: 'Sensor app $sufixo',
        tipo: TipoSensor.temperatura,
        estoque: estoque,
        localizacao: 'Prateleira',
        status: StatusSensor.ativo,
        intervaloComunicacao: 600,
        limites: const LimitesDoSensor(atencaoMax: 30, criticoMax: 35),
      );
      expect(r.erros, isEmpty);
      await app.carregarSensores(estoqueId: estoque.id);
      final sensor = app.sensores.single;
      final buscado = (await app.buscarSensor(sensor.id)).dados!;
      expect(buscado.limites.atencaoMax, 30);
      expect(buscado.intervaloComunicacao, 600);

      // Leitura normal e depois uma acima do limite crítico → alerta automático.
      expect(
        (await app.registrarLeitura(sensor: sensor, valor: '25,5')).erros,
        isEmpty,
      );
      r = await app.registrarLeitura(sensor: sensor, valor: '36');
      expect(r.erros, isEmpty);
      expect(r.mensagem, contains('Consulte o alerta'));

      var pagina = (await app.consultarAlertas(
        filtro: FiltroAlertas(sensorId: sensor.id),
        porPagina: 10,
      )).dados!;
      expect(pagina.total, 1);
      expect(pagina.porPagina, 10);
      final alerta = pagina.alertas.single;
      expect(alerta.severidade, Severidade.critico);
      expect(alerta.limiteUltrapassado, 35);

      expect((await app.reconhecerAlerta(alerta.id)).erros, isEmpty);
      expect(
        (await app.resolverAlerta(
          alerta.id,
          observacoes: 'Resolvido pelo app',
        )).erros,
        isEmpty,
      );
      pagina = (await app.consultarAlertas(
        filtro: FiltroAlertas(sensorId: sensor.id),
      )).dados!;
      expect(pagina.alertas.single.status, StatusAlerta.resolvido);
      expect(pagina.alertas.single.observacoes, 'Resolvido pelo app');

      // Alerta manual, sem valor.
      r = await app.criarAlerta(
        sensor: sensor,
        severidade: Severidade.info,
        mensagem: 'Aviso do app $sufixo',
      );
      expect(r.erros, isEmpty);

      // Gráfico, relatório e exportações.
      final serie = (await app.carregarLeituras(
        TipoSensor.temperatura,
        sensorId: sensor.id,
      )).dados!;
      expect(serie.pontos, isNotEmpty);
      final hoje = DateTime.now();
      final filtro = FiltroRelatorio(
        inicio: hoje.subtract(const Duration(days: 1)),
        fim: hoje,
        sensorId: sensor.id,
      );
      final rel = (await app.carregarRelatorio(filtro)).dados!;
      expect(rel.total, 2);
      expect(rel.alertas, isNotEmpty);
      final csv = (await app.exportarRelatorio('csv', filtro)).dados!;
      expect(
        utf8.decode(csv, allowMalformed: true),
        contains('Sensor app $sufixo'),
      );
      final pdf = (await app.exportarRelatorio('pdf', filtro)).dados!;
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      final csvAlertas = (await app.exportarAlertas(
        'csv',
        FiltroAlertas(sensorId: sensor.id),
      )).dados!;
      expect(
        utf8.decode(csvAlertas, allowMalformed: true),
        contains('Aviso do app'),
      );
      final pdfAlertas = (await app.exportarAlertas(
        'pdf',
        FiltroAlertas(sensorId: sensor.id),
      )).dados!;
      expect(String.fromCharCodes(pdfAlertas.take(4)), '%PDF');

      // Desativações (preservam o histórico).
      expect(
        (await app.definirStatusSensor(sensor.id, ativo: false)).erros,
        isEmpty,
      );
      expect((await app.buscarSensor(sensor.id)).dados!.ativo, isFalse);
      expect((await app.desativarEstoque(estoque.id)).erros, isEmpty);
    });

    test('usuários: cadastro, edição de acessos e desativação', () async {
      await app.carregarEstoques();
      final estoque = app.estoques.first;
      final login = 'app.$sufixo';
      var r = await app.cadastrarUsuario(
        nome: 'Pessoa do App',
        login: login,
        senha: 'Teste@12345',
        confirmar: 'Teste@12345',
        tipo: TipoUsuario.usuario,
        status: StatusConta.ativo,
        estoqueIds: [estoque.id],
      );
      expect(r.erros, isEmpty);
      final u = app.usuarios.firstWhere((u) => u.login == login);
      expect(u.estoqueIds, [estoque.id]);

      r = await app.atualizarUsuario(
        id: u.id,
        nome: 'Pessoa do App Editada',
        login: login,
        tipo: TipoUsuario.usuario,
        status: StatusConta.ativo,
        estoqueIds: const [],
      );
      expect(r.erros, isEmpty);
      final editado = app.usuarios.firstWhere((x) => x.id == u.id);
      expect(editado.nome, 'Pessoa do App Editada');
      expect(editado.estoqueIds, isEmpty);

      // Erro de validação do servidor chega como mensagem legível.
      r = await app.cadastrarUsuario(
        nome: 'Outra',
        login: login,
        senha: 'fraca',
        confirmar: 'fraca',
        tipo: TipoUsuario.usuario,
        status: StatusConta.ativo,
      );
      expect(r.erros, isNotEmpty);

      expect((await app.desativarUsuario(u.id)).erros, isEmpty);
      expect(app.usuarios.firstWhere((x) => x.id == u.id).ativo, isFalse);
    });

    test('Configurações pessoais: nome, foto, tema e senha', () async {
      final segundo = AppState();
      final login = 'conta.$sufixo';
      expect(
        (await app.cadastrarUsuario(
          nome: 'Conta do App',
          login: login,
          senha: 'Teste@12345',
          confirmar: 'Teste@12345',
          tipo: TipoUsuario.usuario,
          status: StatusConta.ativo,
        )).erros,
        isEmpty,
      );
      expect((await segundo.login(login, 'Teste@12345')).erros, isEmpty);

      var r = await segundo.salvarConta(
        nome: 'Conta Renomeada',
        foto: _png,
        nomeArquivoFoto: 'foto.png',
      );
      expect(r.erros, isEmpty);
      expect(segundo.usuarioLogado!.nome, 'Conta Renomeada');
      expect(segundo.usuarioLogado!.foto, isNotNull);

      r = await segundo.salvarConta(nome: 'Conta Renomeada', removerFoto: true);
      expect(r.erros, isEmpty);
      expect(segundo.usuarioLogado!.foto, isNull);

      expect((await segundo.salvarTemaDaConta('escuro')).erros, isEmpty);
      expect((await segundo.carregarConta()).dados!.tema, 'escuro');

      // Senha atual errada: o servidor responde com o erro do campo.
      r = await segundo.salvarConta(
        nome: 'Conta Renomeada',
        senhaAtual: 'Errada@123',
        senha: 'Nova@12345',
        confirmarSenha: 'Nova@12345',
      );
      expect(r.erros.join(' '), contains('senha atual'));

      r = await segundo.salvarConta(
        nome: 'Conta Renomeada',
        senhaAtual: 'Teste@12345',
        senha: 'Nova@12345',
        confirmarSenha: 'Nova@12345',
      );
      expect(r.erros, isEmpty);
      await segundo.logout();
      expect((await segundo.login(login, 'Nova@12345')).erros, isEmpty);
    });
  });
}
