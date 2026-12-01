import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Uma chamada recebida pelo [ServidorFalso] (para os testes conferirem o que o
/// app enviou: caminho, cabeçalhos e corpo).
class Requisicao {
  Requisicao(
    this.metodo,
    this.arquivo,
    this.query,
    this.cabecalhos,
    this.corpo,
  );

  final String metodo;

  /// Ex.: `usuarios.php`.
  final String arquivo;
  final Map<String, String> query;
  final Map<String, String> cabecalhos;
  final Map<String, dynamic> corpo;
}

typedef _Json =
    http.Response Function(Map<String, dynamic> dados, [int status]);

/// Imita a API PHP do ÁKRON (`akron/api/*.php`) em memória, para testar o app
/// sem rede nem banco de dados. As respostas seguem o formato real do backend
/// (revisão 3.1/4.0), conferido contra o servidor de verdade.
class ServidorFalso {
  ServidorFalso() {
    cliente = MockClient(_atender);
  }

  late final MockClient cliente;

  /// Todas as chamadas recebidas, em ordem.
  final List<Requisicao> requisicoes = [];

  static const String senhaDeTeste = 'Teste@123';
  static const String token = 'tokendeteste0123456789abcdef';

  /// Contas conhecidas: login → dados. A senha de teste é `Teste@123` para todos.
  final Map<String, Map<String, dynamic>> usuarios = {
    'admin': _usuario(
      1,
      'Admin de Testes',
      'admin',
      'admin',
      'ativo',
      principal: true,
    ),
    'maria.souza': _usuario(
      2,
      'Maria Souza',
      'maria.souza',
      'usuario',
      'ativo',
      estoques: [1],
    ),
    'joao.silva': _usuario(3, 'João Silva', 'joao.silva', 'usuario', 'inativo'),
  };

  /// Login da sessão atual (dono do token).
  String? _logado;

  /// Estoques (formato de api/estoques.php, com os 3 estados independentes).
  final List<Map<String, dynamic>> estoques = [
    {
      'id': 1,
      'nome': 'Galpão A',
      'descricao': 'Estoque principal',
      'localizacao': 'Mococa',
      'status': 'ativo',
      'criado_em': '2026-10-01 09:00:00',
      'demonstracao': 0,
      'condicao_ambiental': 'atencao',
      'condicao_ambiental_rotulo': 'Atenção',
      'condicao': 'Atenção',
      'comunicacao_estado': 'parcial',
      'comunicacao_rotulo': 'Comunicação parcial',
      'situacao_cadastral': 'ativo',
      'situacao_cadastral_rotulo': 'Ativo',
      'sensores_total': 2,
      'sensores_ativos': 1,
      'sensores_online': 1,
      'sensores_avaliados': 1,
      'sensores_sem_comunicacao': 0,
      'sensores_sem_comunicacao_nomes': [],
      'sensores_criticos': 0,
      'sensores_atencao': 1,
      'alertas_ativos': 2,
      'alertas_criticos_pendentes': 1,
      'ultima_leitura': '2026-10-09 12:00:00',
    },
    {
      'id': 2,
      'nome': 'Depósito Vazio',
      'descricao': '',
      'localizacao': 'Anexo B',
      'status': 'ativo',
      'criado_em': '2026-10-02 09:00:00',
      'demonstracao': 0,
      'condicao_ambiental': 'indisponivel',
      'condicao': 'Indisponível',
      'comunicacao_estado': 'sem_sensores',
      'comunicacao_rotulo': 'Sem sensores',
      'situacao_cadastral': 'ativo',
      'sensores_total': 0,
      'sensores_ativos': 0,
      'sensores_online': 0,
      'sensores_avaliados': 0,
      'sensores_sem_comunicacao': 0,
      'sensores_sem_comunicacao_nomes': [],
      'sensores_criticos': 0,
      'sensores_atencao': 0,
      'alertas_ativos': 0,
      'alertas_criticos_pendentes': 0,
      'ultima_leitura': null,
    },
  ];

  /// Sensores cadastrados (a ordem é a da lista).
  final List<Map<String, dynamic>> sensores = [
    {
      'id': 1,
      'nome': 'Sensor Estufa',
      'tipo': 'temperatura',
      'localizacao': 'Estufa 1',
      'status': 'ativo',
      'criado_em': '2026-10-01 08:00:00',
      'estoque_id': 1,
      'estoque_nome': 'Galpão A',
      'estoque_status': 'ativo',
      'limite_atencao_min': null,
      'limite_atencao_max': '30.00',
      'limite_critico_min': null,
      'limite_critico_max': '35.00',
      'intervalo_comunicacao': 300,
      'comunicacao': 'online',
      'ultimo_valor': '25.50',
      'ultima_leitura': '2026-10-09 12:00:00',
    },
    {
      'id': 2,
      'nome': 'Sensor Umidade Galpão',
      'tipo': 'umidade',
      'localizacao': null,
      'status': 'inativo',
      'criado_em': '2026-10-02 10:30:00',
      'estoque_id': 1,
      'estoque_nome': 'Galpão A',
      'estoque_status': 'ativo',
      'limite_atencao_min': '35.00',
      'limite_atencao_max': '80.00',
      'limite_critico_min': '20.00',
      'limite_critico_max': '90.00',
      'intervalo_comunicacao': 300,
      'comunicacao': 'inativo',
      'ultimo_valor': null,
      'ultima_leitura': null,
    },
  ];

  /// Alertas (um crítico pendente, um de atenção reconhecido e um resolvido).
  final List<Map<String, dynamic>> alertas = [
    {
      'id': 1,
      'sensor_id': 1,
      'sensor_tipo': 'temperatura',
      'sensor_nome': 'Sensor Estufa',
      'severidade': 'critico',
      'mensagem': 'Temperatura acima do limite crítico de 35 °C',
      'valor': 41.5,
      'limite_ultrapassado': 35.0,
      'resolvido': false,
      'status': 'pendente',
      'automatico': true,
      'estoque_id': 1,
      'estoque_nome': 'Galpão A',
      'criado_em': '2026-10-09 13:00:00',
    },
    {
      'id': 2,
      'sensor_id': 2,
      'sensor_tipo': 'umidade',
      'sensor_nome': 'Sensor Umidade Galpão',
      'severidade': 'atencao',
      'mensagem': 'Umidade acima do limite de atenção de 80%',
      'valor': 84.0,
      'limite_ultrapassado': 80.0,
      'resolvido': false,
      'status': 'reconhecido',
      'reconhecido_nome': 'Admin de Testes',
      'reconhecido_em': '2026-10-09 09:30:00',
      'automatico': true,
      'estoque_id': 1,
      'estoque_nome': 'Galpão A',
      'criado_em': '2026-10-09 09:15:00',
    },
    {
      'id': 3,
      'sensor_id': 1,
      'sensor_tipo': 'temperatura',
      'sensor_nome': 'Sensor Estufa',
      'severidade': 'info',
      'mensagem': 'Manutenção preventiva agendada',
      'valor': null,
      'limite_ultrapassado': null,
      'resolvido': true,
      'status': 'resolvido',
      'resolvido_nome': 'Admin de Testes',
      'resolvido_em': '2026-10-08 19:00:00',
      'observacoes': 'Feita pela equipe.',
      'automatico': false,
      'estoque_id': 1,
      'estoque_nome': 'Galpão A',
      'criado_em': '2026-10-08 18:00:00',
    },
  ];

  /// Quando verdadeiro, qualquer chamada autenticada responde 401 (sessão caiu).
  bool sessaoExpirada = false;

  /// Quando verdadeiro, simula servidor fora do ar (falha de conexão).
  bool semConexao = false;

  static Map<String, dynamic> _usuario(
    int id,
    String nome,
    String login,
    String tipo,
    String status, {
    bool principal = false,
    List<int> estoques = const [],
  }) => {
    'id': id,
    'nome': nome,
    'login': login,
    'tipo': tipo,
    'status': status,
    'criado_em': '2026-10-01 09:00:00',
    'tema': 'automatico',
    'foto': null,
    'administrador_principal': principal ? 1 : 0,
    'estoque_ids': estoques,
  };

  Iterable<Requisicao> chamadasA(String arquivo) =>
      requisicoes.where((r) => r.arquivo == arquivo);

  Future<http.Response> _atender(http.Request pedido) async {
    if (semConexao) throw http.ClientException('sem conexão', pedido.url);

    final arquivo = pedido.url.pathSegments.last;
    Map<String, dynamic> corpo;
    final tipo = pedido.headers['content-type'] ?? '';
    if (tipo.contains('multipart/form-data')) {
      // Foto do perfil: os campos simples do formulário viram o corpo.
      corpo = {'multipart': true, ..._camposMultipart(pedido.body)};
    } else {
      corpo = pedido.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(pedido.body) as Map<String, dynamic>;
    }
    requisicoes.add(
      Requisicao(
        pedido.method,
        arquivo,
        pedido.url.queryParameters,
        pedido.headers,
        corpo,
      ),
    );

    http.Response json(Map<String, dynamic> dados, [int status = 200]) =>
        http.Response.bytes(
          utf8.encode(jsonEncode(dados)),
          status,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );

    // status.php e login.php são públicos; o resto exige o token
    if (arquivo == 'status.php') {
      return json({
        'sucesso': true,
        'sistema': 'ÁKRON',
        'versao': '3.1',
        'banco': 'ok',
      });
    }
    if (arquivo == 'login.php') return _login(corpo, json);

    final autorizado = pedido.headers['Authorization'] == 'Bearer $token';
    if (!autorizado || sessaoExpirada) {
      return json({
        'sucesso': false,
        'mensagem': 'Sessão expirada. Faça login novamente.',
      }, 401);
    }

    switch (arquivo) {
      case 'logout.php':
        _logado = null;
        return json({'sucesso': true, 'mensagem': 'Sessão encerrada.'});
      case 'dashboard.php':
        return json({
          'sucesso': true,
          'resumo': _resumo(pedido.url.queryParameters),
        });
      case 'estoques.php':
        return _estoques(pedido, corpo, json);
      case 'conta.php':
        return _conta(pedido, corpo, json);
      case 'sensores.php':
        return _sensores(pedido, corpo, json);
      case 'alertas.php':
        return _alertas(pedido, corpo, json);
      case 'leituras.php':
        if (pedido.method == 'POST') return _registrarLeitura(corpo, json);
        return json(_serie(pedido.url.queryParameters));
      case 'relatorio.php':
        return _relatorio(pedido, json);
      case 'usuarios.php':
        return _usuarios(pedido, corpo, json);
      default:
        return json({'sucesso': false, 'mensagem': 'Não encontrado.'}, 404);
    }
  }

  /// Extrai os campos de texto de um corpo multipart (o arquivo é ignorado).
  Map<String, String> _camposMultipart(String bruto) {
    final campos = <String, String>{};
    final padrao = RegExp(r'name="([^"]+)"\r\n\r\n([^\r]*)\r\n');
    for (final m in padrao.allMatches(bruto)) {
      campos[m.group(1)!] = m.group(2)!;
    }
    if (bruto.contains('name="foto"')) campos['tem_foto'] = '1';
    return campos;
  }

  bool get _admin => usuarios[_logado]?['tipo'] == 'admin';

  http.Response _negado(_Json json) => json({
    'sucesso': false,
    'mensagem': 'Acesso negado.',
    'erros': ['Acesso negado.'],
  }, 403);

  http.Response _recusa(List<String> erros, _Json json) =>
      json({'sucesso': false, 'mensagem': '', 'erros': erros}, 422);

  Map<String, dynamic> _resumo(Map<String, String> q) {
    final estoqueId = int.tryParse(q['estoque_id'] ?? '');
    final atuais = [
      for (final s in sensores)
        if (estoqueId == null || s['estoque_id'] == estoqueId)
          {
            ...s,
            'lido_em': s['ultima_leitura'],
            'ultima_origem': s['ultimo_valor'] == null ? null : 'sensor',
            'situacao_ambiental': s['ultimo_valor'] == null ? null : 'normal',
          },
    ];
    return {
      'estoques_total': estoques.length,
      'sensores_online': 1,
      'sensores_ativos': 1,
      'sensores_total': sensores.length,
      'alertas_pendentes': alertas.where((a) => a['resolvido'] == false).length,
      'estoques_irregulares': 1,
      'estoques_comunicacao': 0,
      'ultima_atualizacao': '2026-10-09 14:30:00',
      'atuais': atuais,
      'alertas_recentes': [
        for (final a in alertas)
          if (a['resolvido'] == false) a,
      ],
      'erro': '',
    };
  }

  http.Response _estoques(
    http.Request pedido,
    Map<String, dynamic> corpo,
    _Json json,
  ) {
    if (pedido.method == 'GET') {
      final id = int.tryParse(pedido.url.queryParameters['id'] ?? '');
      if (id != null) {
        final e = estoques.where((e) => e['id'] == id);
        if (e.isEmpty) {
          return json({
            'sucesso': false,
            'mensagem': 'Estoque não encontrado.',
          }, 404);
        }
        return json({'sucesso': true, 'estoque': e.first});
      }
      return json({'sucesso': true, 'estoques': estoques});
    }
    if (!_admin) return _negado(json);
    switch (corpo['acao']) {
      case 'cadastrar':
        estoques.add({
          ...estoques.last,
          'id': estoques.length + 1,
          'nome': corpo['nome'],
          'localizacao': corpo['localizacao'],
          'descricao': corpo['descricao'],
          'status': corpo['status'],
        });
        return json({
          'sucesso': true,
          'mensagem': 'Estoque salvo com sucesso.',
          'erros': const [],
        });
      case 'atualizar':
        estoques.firstWhere((e) => e['id'] == corpo['id'])
          ..['nome'] = corpo['nome']
          ..['localizacao'] = corpo['localizacao']
          ..['descricao'] = corpo['descricao']
          ..['status'] = corpo['status'];
        return json({
          'sucesso': true,
          'mensagem': 'Estoque salvo com sucesso.',
          'erros': const [],
        });
      case 'desativar':
        estoques.firstWhere((e) => e['id'] == corpo['id'])['status'] =
            'inativo';
        return json({
          'sucesso': true,
          'mensagem': 'Estoque desativado. Histórico preservado.',
          'erros': const [],
        });
    }
    return json({
      'sucesso': false,
      'mensagem': 'Ação desconhecida.',
      'erros': const ['Ação desconhecida.'],
    }, 400);
  }

  http.Response _sensores(
    http.Request pedido,
    Map<String, dynamic> corpo,
    _Json json,
  ) {
    if (pedido.method == 'GET') {
      final q = pedido.url.queryParameters;
      final id = int.tryParse(q['id'] ?? '');
      if (id != null) {
        final s = sensores.where((s) => s['id'] == id);
        return s.isEmpty
            ? json({'sucesso': false, 'sensor': null}, 404)
            : json({'sucesso': true, 'sensor': s.first});
      }
      final estoqueId = int.tryParse(q['estoque_id'] ?? '');
      return json({
        'sucesso': true,
        'erros': const [],
        'sensores': [
          for (final s in sensores)
            if (estoqueId == null || s['estoque_id'] == estoqueId) s,
        ],
      });
    }
    if (!_admin) return _negado(json);

    switch (corpo['acao']) {
      case 'cadastrar':
        sensores.add({
          'id': sensores.length + 1,
          'nome': corpo['nome'],
          'tipo': corpo['tipo'],
          'localizacao': (corpo['localizacao'] as String).isEmpty
              ? null
              : corpo['localizacao'],
          'status': corpo['status'],
          'criado_em': '2026-10-09 15:00:00',
          'estoque_id': corpo['estoque_id'],
          'estoque_nome': estoques.firstWhere(
            (e) => e['id'] == corpo['estoque_id'],
          )['nome'],
          'intervalo_comunicacao': corpo['intervalo_comunicacao'],
          'limite_atencao_min': corpo['limite_atencao_min'],
          'limite_atencao_max': corpo['limite_atencao_max'],
          'limite_critico_min': corpo['limite_critico_min'],
          'limite_critico_max': corpo['limite_critico_max'],
          'comunicacao': 'sem_comunicacao',
        });
        return json({
          'sucesso': true,
          'mensagem': 'Sensor cadastrado com sucesso!',
          'erros': const [],
        });
      case 'atualizar':
        sensores.firstWhere((s) => s['id'] == corpo['sensor_id'])
          ..['nome'] = corpo['nome']
          ..['tipo'] = corpo['tipo']
          ..['estoque_id'] = corpo['estoque_id']
          ..['status'] = corpo['status']
          ..['intervalo_comunicacao'] = corpo['intervalo_comunicacao']
          ..['limite_atencao_max'] = corpo['limite_atencao_max'];
        return json({
          'sucesso': true,
          'mensagem': 'Sensor atualizado com sucesso!',
          'erros': const [],
        });
      case 'toggle_status':
        sensores.firstWhere((s) => s['id'] == corpo['sensor_id'])['status'] =
            corpo['novo_status'];
        return json({
          'sucesso': true,
          'mensagem': 'Status do sensor atualizado.',
          'erros': const [],
        });
    }
    return json({
      'sucesso': false,
      'mensagem': 'Ação desconhecida.',
      'erros': const ['Ação desconhecida.'],
    }, 400);
  }

  /// POST alertas.php acao=criar (mesmas validações do AlertaController).
  http.Response _criarAlerta(Map<String, dynamic> corpo, _Json json) {
    final sensor = sensores.where((s) => s['id'] == corpo['sensor_id']);
    final mensagem = '${corpo['mensagem'] ?? ''}'.trim();
    final erros = <String>[
      if (sensor.isEmpty) 'Sensor não encontrado.',
      if (!['info', 'atencao', 'critico'].contains(corpo['severidade']))
        'Severidade inválida.',
      if (mensagem.length < 3)
        'A mensagem do alerta deve ter ao menos 3 caracteres.',
    ];
    if (erros.isNotEmpty) return _recusa(erros, json);

    final valor = corpo['valor'] == null
        ? null
        : double.tryParse('${corpo['valor']}'.replaceAll(',', '.'));
    final id =
        alertas.map((a) => a['id'] as int).reduce((a, b) => a > b ? a : b) + 1;
    alertas.insert(0, {
      'id': id,
      'sensor_id': sensor.first['id'],
      'sensor_tipo': sensor.first['tipo'],
      'sensor_nome': sensor.first['nome'],
      'severidade': corpo['severidade'],
      'mensagem': mensagem,
      'valor': valor,
      'limite_ultrapassado': null,
      'resolvido': false,
      'status': 'pendente',
      'automatico': false,
      'estoque_id': sensor.first['estoque_id'],
      'estoque_nome': sensor.first['estoque_nome'],
      'criado_em': '2026-10-09 16:00:00',
    });
    return json({
      'sucesso': true,
      'mensagem': 'Alerta criado com sucesso.',
      'erros': const [],
      'id': id,
    });
  }

  /// POST leituras.php: grava a leitura e, para temperatura acima de 35 °C,
  /// cria o alerta crítico (sem duplicar um igual ainda pendente).
  http.Response _registrarLeitura(Map<String, dynamic> corpo, _Json json) {
    if (!_admin) return _negado(json);
    final sensor = sensores.where((s) => s['id'] == corpo['sensor_id']);
    if (sensor.isEmpty) return _recusa(['Sensor não encontrado.'], json);
    if (sensor.first['status'] != 'ativo') {
      return _recusa([
        'O sensor "${sensor.first['nome']}" está inativo e não pode enviar leituras.',
      ], json);
    }
    final valor = double.tryParse('${corpo['valor']}'.replaceAll(',', '.'));
    if (valor == null) {
      return _recusa([
        'Informe o valor da leitura como um número (ex.: 36,5).',
      ], json);
    }
    if (sensor.first['tipo'] != 'temperatura' || valor <= 35) {
      return json({
        'sucesso': true,
        'mensagem': 'Leitura registrada.',
        'erros': const [],
        'alerta': null,
      });
    }
    final id = alertas.length + 10;
    alertas.insert(0, {
      'id': id,
      'sensor_id': sensor.first['id'],
      'sensor_tipo': 'temperatura',
      'sensor_nome': sensor.first['nome'],
      'severidade': 'critico',
      'mensagem': 'Temperatura acima do limite crítico de 35 °C',
      'valor': valor,
      'limite_ultrapassado': 35.0,
      'resolvido': false,
      'status': 'pendente',
      'automatico': true,
      'estoque_id': sensor.first['estoque_id'],
      'estoque_nome': sensor.first['estoque_nome'],
      'criado_em': '2026-10-09 16:05:00',
    });
    return json({
      'sucesso': true,
      'mensagem': 'Leitura registrada. Alerta crítico gerado automaticamente.',
      'erros': const [],
      'alerta': {'id': id, 'severidade': 'critico', 'novo': true},
    });
  }

  http.Response _alertas(
    http.Request pedido,
    Map<String, dynamic> corpo,
    _Json json,
  ) {
    if (pedido.method == 'GET') {
      final q = pedido.url.queryParameters;
      final filtrados = alertas.where((a) {
        if (q['estoque_id'] != null &&
            '${a['estoque_id']}' != q['estoque_id']) {
          return false;
        }
        if (q['sensor_id'] != null && '${a['sensor_id']}' != q['sensor_id']) {
          return false;
        }
        if (q['severidade'] != null && a['severidade'] != q['severidade']) {
          return false;
        }
        if (q['status'] != null && a['status'] != q['status']) return false;
        return true;
      }).toList();
      if (q['formato'] == 'csv' || q['formato'] == 'pdf') {
        final conteudo = q['formato'] == 'pdf'
            ? '%PDF-1.4 alertas'
            : 'ID;Gravidade;Mensagem\n${filtrados.map((a) => '${a['id']};${a['severidade']};${a['mensagem']}').join('\n')}';
        return http.Response.bytes(
          utf8.encode(conteudo),
          200,
          headers: {
            'content-type': q['formato'] == 'pdf'
                ? 'application/pdf'
                : 'text/csv; charset=utf-8',
          },
        );
      }
      final porPagina = int.tryParse(q['por_pagina'] ?? '') ?? 50;
      final pagina = int.tryParse(q['pagina'] ?? '') ?? 1;
      int ativos(String sev) => filtrados
          .where((a) => a['severidade'] == sev && a['resolvido'] == false)
          .length;
      return json({
        'sucesso': true,
        'alertas': filtrados
            .skip((pagina - 1) * porPagina)
            .take(porPagina)
            .toList(),
        'contagem': {
          'critico': ativos('critico'),
          'atencao': ativos('atencao'),
          'info': ativos('info'),
        },
        'total': filtrados.length,
        'pagina': pagina,
        'por_pagina': porPagina,
      });
    }

    if (!_admin) return _negado(json);
    if (corpo['acao'] == 'criar') return _criarAlerta(corpo, json);
    final alvo = alertas.where((a) => a['id'] == corpo['alerta_id']);
    if (alvo.isEmpty) return _recusa(['Alerta não encontrado.'], json);
    if (corpo['acao'] == 'reconhecer') {
      alvo.first
        ..['status'] = 'reconhecido'
        ..['reconhecido_nome'] = 'Admin de Testes'
        ..['reconhecido_em'] = '2026-10-09 16:10:00';
      return json({
        'sucesso': true,
        'mensagem': 'Alerta reconhecido.',
        'erros': const [],
      });
    }
    if (corpo['acao'] == 'resolver') {
      alvo.first
        ..['resolvido'] = true
        ..['status'] = 'resolvido'
        ..['resolvido_nome'] = 'Admin de Testes'
        ..['resolvido_em'] = '2026-10-09 16:20:00'
        ..['observacoes'] = corpo['observacoes'];
      return json({
        'sucesso': true,
        'mensagem': 'Alerta marcado como resolvido.',
        'erros': const [],
      });
    }
    return json({
      'sucesso': false,
      'mensagem': 'Ação desconhecida.',
      'erros': const ['Ação desconhecida.'],
    }, 400);
  }

  /// GET leituras.php: série de um tipo (pontos com lacuna, atuais e janela).
  Map<String, dynamic> _serie(Map<String, String> q) {
    final tipo = q['sensor'] ?? 'temperatura';
    final sensorId = int.tryParse(q['sensor_id'] ?? '');
    final doTipo = sensores.where(
      (s) => s['tipo'] == tipo && (sensorId == null || s['id'] == sensorId),
    );
    final comPontos = tipo == 'temperatura' && doTipo.isNotEmpty;
    return {
      'sucesso': true,
      'sensor': tipo,
      'horas': int.tryParse(q['horas'] ?? '') ?? 24,
      'pontos': [
        if (comPontos)
          for (var h = 0; h < 12; h++)
            {
              'sensor_id': 1,
              'sensor_nome': 'Sensor Estufa',
              'sensor_tipo': 'temperatura',
              'estoque_id': 1,
              'lido_em':
                  '2026-10-09 ${(h + 6).toString().padLeft(2, '0')}:00:00',
              'valor': 22.0 + h * 0.5,
              'amostras': h == 3 ? 4 : 1,
              'limite_atencao_max': '30.00',
              'limite_critico_max': '35.00',
              'lacuna_antes': h == 6,
            },
      ],
      'atuais': [
        for (final s in doTipo)
          {
            ...s,
            'lido_em': s['ultima_leitura'],
            'situacao_ambiental': 'normal',
            'ultima_origem': 'sensor',
          },
      ],
      'lacunas': [
        if (comPontos)
          {
            'sensor_id': 1,
            'de': '2026-10-09 11:00:00',
            'ate': '2026-10-09 12:00:00',
            'segundos': 3600,
            'aberta': false,
          },
      ],
      'sensores_desatualizados': const [],
      'janela': {'inicio': '2026-10-09 06:00:00', 'fim': '2026-10-09 18:00:00'},
      'total': comPontos ? 144 : 0,
    };
  }

  http.Response _relatorio(http.Request pedido, _Json json) {
    final q = pedido.url.queryParameters;
    if (q['formato'] == 'csv' || q['formato'] == 'pdf') {
      return http.Response.bytes(
        utf8.encode(
          q['formato'] == 'pdf'
              ? '%PDF-1.4 relatorio'
              : 'Data;Sensor;Valor\n09/10/2026;Sensor Estufa;25.5',
        ),
        200,
        headers: {
          'content-type': q['formato'] == 'pdf'
              ? 'application/pdf'
              : 'text/csv; charset=utf-8',
        },
      );
    }
    return json({
      'sucesso': true,
      'leituras': [
        {
          'sensor_id': 1,
          'sensor_tipo': 'temperatura',
          'sensor_nome': 'Sensor Estufa',
          'estoque_id': 1,
          'estoque_nome': 'Galpão A',
          'valor': 25.5,
          'lido_em': '2026-10-09 12:00:00',
          'situacao': 'normal',
          'origem': 'sensor',
        },
        {
          'sensor_id': 1,
          'sensor_tipo': 'temperatura',
          'sensor_nome': 'Sensor Estufa',
          'estoque_id': 1,
          'estoque_nome': 'Galpão A',
          'valor': 31.0,
          'lido_em': '2026-10-09 11:00:00',
          'situacao': 'atencao',
          'origem': 'manual',
        },
      ],
      'resumo': [
        {
          'sensor_tipo': 'temperatura',
          'total': 2,
          'media': 28.25,
          'minimo': 25.5,
          'maximo': 31.0,
          'fora_limites': 1,
        },
      ],
      'alertas': [alertas.first],
      'total': 2,
      'total_alertas': 1,
      'segundos_fora_limites': 600,
      'erro': '',
    });
  }

  http.Response _conta(
    http.Request pedido,
    Map<String, dynamic> corpo,
    _Json json,
  ) {
    final conta = usuarios[_logado]!;
    if (pedido.method == 'GET') {
      return json({'sucesso': true, 'usuario': conta});
    }

    if (corpo['acao'] == 'tema') {
      conta['tema'] = corpo['tema'];
      return json({
        'sucesso': true,
        'mensagem': 'Tema salvo para sua conta.',
        'erros': const [],
      });
    }
    // Erros por campo (objeto), como o ContaController de verdade.
    final erros = <String, String>{};
    if ('${corpo['nome'] ?? ''}'.trim().length < 3) {
      erros['nome'] = 'Informe o nome completo.';
    }
    if ((corpo['senha'] ?? '') != '' && corpo['senha_atual'] != senhaDeTeste) {
      erros['senha_atual'] = 'A senha atual não confere.';
    }
    if (erros.isNotEmpty) {
      return json({'sucesso': false, 'mensagem': '', 'erros': erros}, 422);
    }
    conta['nome'] = corpo['nome'];
    if (corpo['remover_foto'] == '1') conta['foto'] = null;
    if (corpo['tem_foto'] == '1') {
      conta['foto'] =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAFElEQVR4nGP0z25lwAaYsIoOWgkA/YwB';
    }
    return json({
      'sucesso': true,
      'mensagem': 'Sua conta foi atualizada.',
      'erros': const [],
    });
  }

  http.Response _login(Map<String, dynamic> corpo, _Json json) {
    final conta = usuarios[corpo['login']];
    if (conta == null || corpo['senha'] != senhaDeTeste) {
      return json({
        'sucesso': false,
        'mensagem': 'Login ou senha inválidos.',
      }, 401);
    }
    if (conta['status'] != 'ativo') {
      return json({
        'sucesso': false,
        'mensagem': 'Conta inativa. Contate um administrador.',
      }, 401);
    }
    _logado = corpo['login'];
    return json({
      'sucesso': true,
      'mensagem': 'Login realizado com sucesso.',
      'usuario': conta,
      'token': token,
    });
  }

  http.Response _usuarios(
    http.Request pedido,
    Map<String, dynamic> corpo,
    _Json json,
  ) {
    if (!_admin) return _negado(json);
    if (pedido.method == 'GET') {
      final login = pedido.url.queryParameters['login'];
      if (login == null) {
        return json({'sucesso': true, 'usuarios': usuarios.values.toList()});
      }
      final achado = usuarios[login];
      return json({
        'sucesso': achado != null,
        'usuario': achado,
      }, achado != null ? 200 : 404);
    }

    switch (corpo['acao']) {
      case 'cadastrar':
        final erros = <String>[
          if ((corpo['nome'] as String).trim().length < 3)
            'Nome deve ter ao menos 3 caracteres.',
          if (usuarios.containsKey(corpo['login']))
            'Este login já está em uso.',
          if (corpo['senha'] != corpo['confirmar'])
            'A confirmação da senha não confere.',
        ];
        if (erros.isNotEmpty) return _recusa(erros, json);
        usuarios[corpo['login']] = _usuario(
          usuarios.length + 1,
          corpo['nome'],
          corpo['login'],
          corpo['tipo'],
          corpo['status'],
          estoques: [for (final id in corpo['estoque_ids'] as List) id as int],
        );
        return json({
          'sucesso': true,
          'mensagem': 'Usuário cadastrado com sucesso!',
          'erros': const [],
        });

      case 'atualizar':
        final conta = usuarios.values.firstWhere((u) => u['id'] == corpo['id']);
        if (conta['administrador_principal'] == 1 && corpo['tipo'] != 'admin') {
          return _recusa([
            'O administrador principal não pode ser alterado.',
          ], json);
        }
        usuarios.remove(conta['login']);
        conta
          ..['nome'] = corpo['nome']
          ..['login'] = corpo['login']
          ..['tipo'] = corpo['tipo']
          ..['status'] = corpo['status'];
        if (corpo.containsKey('estoque_ids')) {
          conta['estoque_ids'] = [
            for (final id in corpo['estoque_ids'] as List) id as int,
          ];
        }
        usuarios[conta['login']] = conta;
        return json({
          'sucesso': true,
          'mensagem': 'Usuário atualizado com sucesso!',
          'erros': const [],
        });

      case 'desativar':
        usuarios.values.firstWhere((u) => u['id'] == corpo['id'])['status'] =
            'inativo';
        return json({
          'sucesso': true,
          'mensagem': 'Usuário desativado. O histórico foi preservado.',
          'erros': const [],
        });
    }
    return json({
      'sucesso': false,
      'mensagem': 'Ação desconhecida.',
      'erros': const ['Ação desconhecida.'],
    }, 400);
  }
}
