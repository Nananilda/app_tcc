import 'package:flutter/foundation.dart';

import '../models/alerta.dart';
import '../models/estoque.dart';
import '../models/filtros.dart';
import '../models/leitura.dart';
import '../models/painel.dart';
import '../models/sensor.dart';
import '../models/usuario.dart';
import '../services/api_service.dart';

/// Resultado padrão de operações que retornam mensagem de sucesso + erros,
/// no mesmo espírito dos controllers PHP (`['mensagem' => ..., 'erros' => ...]`).
class ResultadoOperacao {
  final String mensagem;
  final List<String> erros;

  const ResultadoOperacao({this.mensagem = '', this.erros = const []});

  bool get temErro => erros.isNotEmpty;
  bool get temSucesso => mensagem.isNotEmpty;
}

/// Resposta de uma consulta de dados: ou traz [dados], ou traz o [erro]
/// (já em texto amigável) para a tela exibir.
class Resposta<T> {
  final T? dados;
  final String? erro;

  const Resposta.sucesso(T this.dados) : erro = null;
  const Resposta.falha(String this.erro) : dados = null;

  bool get ok => erro == null;
}

/// Situação da conexão com o servidor (api/status.php).
class StatusServidor {
  final bool conectado;
  final String mensagem;

  const StatusServidor({required this.conectado, required this.mensagem});
}

/// Estado global do app: sessão do usuário logado e cache local dos dados
/// vindos da API (api/*.php), que por sua vez lê/escreve no MySQL através do
/// PHP — o app nunca acessa o banco diretamente.
class AppState extends ChangeNotifier {
  AppState({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;

  // ── Sessão ──────────────────────────────────────────────────────────────

  Usuario? _usuarioLogado;
  String? _avisoLogin;

  /// Avisa o roteador SOMENTE quando a sessão muda (entrou, saiu, caiu ou o
  /// perfil mudou). Se o roteador ouvisse o AppState inteiro, cada
  /// carregamento de dados recriaria as telas abertas (formulários perderiam
  /// o que foi digitado e o "voltar" depois de salvar não funcionaria).
  final ValueNotifier<int> mudancaDeSessao = ValueNotifier(0);

  void _avisarMudancaDeSessao() => mudancaDeSessao.value++;

  Usuario? get usuarioLogado => _usuarioLogado;
  bool get estaLogado => _usuarioLogado != null;
  bool get ehAdmin => _usuarioLogado?.tipo == TipoUsuario.admin;

  /// Foto do perfil do usuário logado (PNG), ou nulo.
  Uint8List? get fotoPerfil => _usuarioLogado?.foto;

  /// Mensagem a mostrar na tela de login (ex.: "Sessão expirada").
  String? get avisoLogin => _avisoLogin;

  /// Marca o aviso como já exibido.
  void limparAvisoLogin() => _avisoLogin = null;

  /// Chamado com o tema salvo na conta (`claro`/`escuro`/`automatico`) depois
  /// do login. O `main.dart` liga isto ao [TemaController].
  void Function(String? tema)? aoCarregarTemaDaConta;

  Future<ResultadoOperacao> login(String login, String senha) async {
    final loginLimpo = login.trim();
    if (loginLimpo.isEmpty || senha.isEmpty) {
      return const ResultadoOperacao(erros: ['Preencha todos os campos.']);
    }

    try {
      final resposta = await _api.login(loginLimpo, senha);
      if (resposta['sucesso'] != true) {
        return ResultadoOperacao(
          erros: [
            resposta['mensagem'] as String? ?? 'Login ou senha inválidos.',
          ],
        );
      }
      _usuarioLogado = Usuario.fromJson(
        Map<String, dynamic>.from(resposta['usuario'] as Map),
      );
      _avisoLogin = null;
      notifyListeners();
      _avisarMudancaDeSessao();
      aoCarregarTemaDaConta?.call(_usuarioLogado!.tema);
      carregarConta(); // foto e preferências; falha aqui não impede o login
      return const ResultadoOperacao(mensagem: 'Login realizado com sucesso.');
    } on ApiException catch (e) {
      return ResultadoOperacao(erros: [e.mensagem]);
    } on TypeError {
      return const ResultadoOperacao(
        erros: ['Resposta inesperada do servidor.'],
      );
    }
  }

  Future<void> logout() async {
    try {
      await _api.logout();
    } on ApiException {
      // Mesmo se a chamada falhar, encerramos a sessão localmente.
    }
    _encerrarSessaoLocal(aviso: 'Você saiu do sistema.');
  }

  /// Limpa sessão e dados em memória e avisa o roteador (que volta ao login).
  void _encerrarSessaoLocal({String? aviso}) {
    _api.esquecerSessao();
    _usuarioLogado = null;
    _avisoLogin = aviso;
    _sensores = [];
    _usuarios = [];
    _estoques = [];
    _mensagemFlash = null;
    notifyListeners();
    _avisarMudancaDeSessao();
  }

  // ── Mensagem de sucesso entre telas ─────────────────────────────────────

  String? _mensagemFlash;

  /// Guarda uma mensagem de sucesso para a próxima tela exibir (equivale a
  /// `redirecionarComMensagem()` do web).
  void definirMensagem(String mensagem) => _mensagemFlash = mensagem;

  /// Devolve (e apaga) a mensagem guardada por [definirMensagem].
  String? consumirMensagem() {
    final m = _mensagemFlash;
    _mensagemFlash = null;
    return m;
  }

  // ── Servidor ────────────────────────────────────────────────────────────

  /// Testa o endereço configurado (api/status.php) e informa se o servidor e o
  /// banco de dados estão respondendo.
  Future<StatusServidor> verificarServidor() async {
    try {
      final r = await _api.status();
      if (r['sucesso'] == true) {
        return const StatusServidor(
          conectado: true,
          mensagem: 'Servidor conectado',
        );
      }
      return StatusServidor(
        conectado: false,
        mensagem: r['mensagem'] as String? ?? 'Servidor indisponível',
      );
    } on ApiException catch (e) {
      return StatusServidor(conectado: false, mensagem: e.mensagem);
    }
  }

  /// Testa um endereço de servidor informado pelo usuário, sem alterá-lo
  /// (usado pelo diálogo "Servidor" antes de salvar).
  Future<StatusServidor> testarEndereco(String url) async {
    try {
      final r = await _api.statusEm(url);
      if (r['sucesso'] == true) {
        final versao = r['versao'];
        return StatusServidor(
          conectado: true,
          mensagem:
              'Conectado${versao != null ? ' — ÁKRON v$versao' : ''} (banco de dados OK)',
        );
      }
      return StatusServidor(
        conectado: false,
        mensagem: r['mensagem'] as String? ?? 'Servidor indisponível',
      );
    } on ApiException catch (e) {
      return StatusServidor(conectado: false, mensagem: e.mensagem);
    }
  }

  // ── Utilitários internos ────────────────────────────────────────────────

  /// Extrai a lista de erros de uma resposta da API (ou usa [padrao]). O
  /// servidor devolve `erros` como lista ou como objeto campo → mensagem.
  List<String> _erros(Map<String, dynamic> resposta, String padrao) {
    final erros = resposta['erros'];
    if (erros is List && erros.isNotEmpty) {
      return erros.map((e) => '$e').toList();
    }
    if (erros is Map && erros.isNotEmpty) {
      return erros.values.map((e) => '$e').toList();
    }
    final mensagem = resposta['mensagem'];
    if (mensagem is String && mensagem.isNotEmpty) return [mensagem];
    return [padrao];
  }

  /// Converte a resposta de uma ação (cadastrar, desativar...) em [ResultadoOperacao].
  ResultadoOperacao _resultado(
    Map<String, dynamic> resposta,
    String erroPadrao,
  ) {
    if (resposta['sucesso'] == true) {
      final mensagem = resposta['mensagem'] as String?;
      return ResultadoOperacao(
        mensagem: (mensagem == null || mensagem.isEmpty)
            ? 'Operação concluída.'
            : mensagem,
      );
    }
    return ResultadoOperacao(erros: _erros(resposta, erroPadrao));
  }

  /// Executa uma ação traduzindo as exceções da API em [ResultadoOperacao].
  /// Se o servidor encerrou a sessão, volta ao login.
  Future<ResultadoOperacao> _executar(
    Future<ResultadoOperacao> Function() acao,
  ) async {
    try {
      return await acao();
    } on SessaoExpiradaException catch (e) {
      _encerrarSessaoLocal(aviso: e.mensagem);
      return ResultadoOperacao(erros: [e.mensagem]);
    } on ApiException catch (e) {
      return ResultadoOperacao(erros: [e.mensagem]);
    } on TypeError {
      return const ResultadoOperacao(
        erros: ['Resposta inesperada do servidor.'],
      );
    }
  }

  /// Executa uma consulta traduzindo as exceções da API em [Resposta].
  Future<Resposta<T>> _consultar<T>(Future<T> Function() consulta) async {
    try {
      return Resposta.sucesso(await consulta());
    } on SessaoExpiradaException catch (e) {
      _encerrarSessaoLocal(aviso: e.mensagem);
      return Resposta.falha(e.mensagem);
    } on ApiException catch (e) {
      return Resposta.falha(e.mensagem);
    } on TypeError {
      return const Resposta.falha('Resposta inesperada do servidor.');
    }
  }

  /// Ações de gestão: o servidor também bloqueia; aqui é só retorno imediato.
  Future<ResultadoOperacao>? _exigirAdmin() => ehAdmin
      ? null
      : Future.value(const ResultadoOperacao(erros: ['Acesso negado.']));

  // ── Painel ──────────────────────────────────────────────────────────────

  Future<Resposta<ResumoPainel>> carregarResumo({int? estoqueId}) {
    return _consultar(() async {
      final r = await _api.dashboard(estoqueId: estoqueId);
      if (r['sucesso'] != true) {
        throw ApiException(_erros(r, 'Erro ao carregar o painel.').first);
      }
      return ResumoPainel.fromJson(
        Map<String, dynamic>.from(r['resumo'] as Map),
      );
    });
  }

  // ── Estoques ────────────────────────────────────────────────────────────

  List<Estoque> _estoques = [];
  List<Estoque> get estoques => List.unmodifiable(_estoques);

  /// Estoques ATIVOS (os únicos que aceitam novos sensores e leituras).
  List<Estoque> get estoquesAtivos =>
      _estoques.where((e) => e.ativo).toList(growable: false);

  Future<ResultadoOperacao> carregarEstoques() {
    return _executar(() async {
      final r = await _api.listarEstoques();
      if (r['sucesso'] != true) {
        return ResultadoOperacao(
          erros: _erros(r, 'Erro ao carregar estoques.'),
        );
      }
      _estoques = (r['estoques'] as List)
          .map((e) => Estoque.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      notifyListeners();
      return const ResultadoOperacao();
    });
  }

  Future<Resposta<Estoque>> buscarEstoque(int id) {
    return _consultar(() async {
      final r = await _api.buscarEstoque(id);
      if (r['sucesso'] != true || r['estoque'] == null) {
        throw ApiException(
          _erros(r, 'Estoque inexistente ou sem permissão de acesso.').first,
        );
      }
      return Estoque.fromJson(Map<String, dynamic>.from(r['estoque'] as Map));
    });
  }

  List<String> _validarEstoque(String nome) => [
    if (nome.trim().length < 3) 'Informe um nome com pelo menos 3 caracteres.',
  ];

  Future<ResultadoOperacao> salvarEstoque({
    int? id,
    required String nome,
    String descricao = '',
    String localizacao = '',
    bool ativo = true,
  }) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;
    final erros = _validarEstoque(nome);
    if (erros.isNotEmpty) return Future.value(ResultadoOperacao(erros: erros));

    return _executar(() async {
      final r = id == null
          ? await _api.cadastrarEstoque(
              nome: nome.trim(),
              descricao: descricao.trim(),
              localizacao: localizacao.trim(),
              status: ativo ? 'ativo' : 'inativo',
            )
          : await _api.atualizarEstoque(
              id: id,
              nome: nome.trim(),
              descricao: descricao.trim(),
              localizacao: localizacao.trim(),
              status: ativo ? 'ativo' : 'inativo',
            );
      final resultado = _resultado(r, 'Não foi possível salvar o estoque.');
      if (!resultado.temErro) await carregarEstoques();
      return resultado;
    });
  }

  /// Desativa o estoque (o histórico de sensores, leituras e alertas é preservado).
  Future<ResultadoOperacao> desativarEstoque(int id) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;
    return _executar(() async {
      final r = await _api.desativarEstoque(id);
      final resultado = _resultado(r, 'Não foi possível desativar o estoque.');
      if (!resultado.temErro) await carregarEstoques();
      return resultado;
    });
  }

  // ── Sensores ────────────────────────────────────────────────────────────

  List<Sensor> _sensores = [];
  List<Sensor> get sensores => List.unmodifiable(_sensores);

  Future<ResultadoOperacao> carregarSensores({int? estoqueId}) {
    return _executar(() async {
      final r = await _api.listarSensores(estoqueId: estoqueId);
      if (r['sucesso'] != true) {
        return ResultadoOperacao(
          erros: _erros(r, 'Erro ao carregar sensores.'),
        );
      }
      _sensores = (r['sensores'] as List)
          .map((e) => Sensor.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      notifyListeners();
      return const ResultadoOperacao();
    });
  }

  Future<Resposta<Sensor>> buscarSensor(int id) {
    return _consultar(() async {
      final r = await _api.buscarSensor(id);
      if (r['sucesso'] != true || r['sensor'] == null) {
        throw const ApiException(
          'Sensor inexistente ou sem permissão de acesso.',
        );
      }
      return Sensor.fromJson(Map<String, dynamic>.from(r['sensor'] as Map));
    });
  }

  /// Validações comuns ao cadastro e à edição de sensor (a API valida de novo).
  List<String> _validarSensor({
    required String nome,
    required TipoSensor? tipo,
    required Estoque? estoque,
    required int intervaloComunicacao,
    required LimitesDoSensor limites,
  }) {
    return [
      if (nome.trim().length < 3)
        'Nome do sensor deve ter ao menos 3 caracteres.',
      if (tipo == null) 'Selecione o tipo do sensor.',
      if (estoque == null) 'Selecione o estoque do sensor.',
      if (intervaloComunicacao < 1 || intervaloComunicacao > 86400)
        'O prazo de comunicação deve ficar entre 1 e 86400 segundos.',
      ?limites.validar(),
    ];
  }

  /// Cadastra ([sensorId] nulo) ou atualiza um sensor. Gestão de sensores é
  /// EXCLUSIVA de administradores — o servidor também bloqueia.
  Future<ResultadoOperacao> salvarSensor({
    int? sensorId,
    required String nome,
    required TipoSensor? tipo,
    required Estoque? estoque,
    required String localizacao,
    required StatusSensor status,
    int intervaloComunicacao = 300,
    LimitesDoSensor limites = const LimitesDoSensor(),
  }) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;
    final erros = _validarSensor(
      nome: nome,
      tipo: tipo,
      estoque: estoque,
      intervaloComunicacao: intervaloComunicacao,
      limites: limites,
    );
    if (erros.isNotEmpty) return Future.value(ResultadoOperacao(erros: erros));

    return _executar(() async {
      final r = sensorId == null
          ? await _api.cadastrarSensor(
              nome: nome.trim(),
              tipo: tipo!.chave,
              estoqueId: estoque!.id,
              localizacao: localizacao.trim(),
              status: status.chave,
              intervaloComunicacao: intervaloComunicacao,
              limites: limites.paraApi(),
            )
          : await _api.atualizarSensor(
              sensorId: sensorId,
              nome: nome.trim(),
              tipo: tipo!.chave,
              estoqueId: estoque!.id,
              localizacao: localizacao.trim(),
              status: status.chave,
              intervaloComunicacao: intervaloComunicacao,
              limites: limites.paraApi(),
            );
      return _resultado(
        r,
        sensorId == null
            ? 'Não foi possível cadastrar o sensor.'
            : 'Não foi possível atualizar o sensor.',
      );
    });
  }

  /// Ativa ou desativa um sensor (leituras e alertas são preservados).
  Future<ResultadoOperacao> definirStatusSensor(
    int sensorId, {
    required bool ativo,
  }) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;
    return _executar(() async {
      final r = await _api.alternarStatusSensor(
        sensorId: sensorId,
        novoStatus: ativo ? 'ativo' : 'inativo',
      );
      return _resultado(r, 'Não foi possível alterar a situação do sensor.');
    });
  }

  // ── Alertas ─────────────────────────────────────────────────────────────

  /// Uma página da lista de alertas (sem guardar em memória global: cada tela
  /// consulta o que precisa).
  Future<Resposta<PaginaAlertas>> consultarAlertas({
    FiltroAlertas filtro = const FiltroAlertas(),
    int pagina = 1,
    int porPagina = 10,
  }) {
    return _consultar(() async {
      final r = await _api.listarAlertas(
        pagina: pagina,
        porPagina: porPagina,
        estoqueId: filtro.estoqueId,
        sensorId: filtro.sensorId,
        severidade: filtro.severidade?.chave,
        status: filtro.status?.chave,
        dataInicial: filtro.dataInicial == null
            ? null
            : dataApi(filtro.dataInicial!),
        dataFinal: filtro.dataFinal == null ? null : dataApi(filtro.dataFinal!),
      );
      if (r['sucesso'] != true) {
        throw ApiException(_erros(r, 'Erro ao carregar alertas.').first);
      }
      final contagem = r['contagem'];
      return PaginaAlertas(
        alertas: (r['alertas'] as List)
            .map((e) => Alerta.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        total: (r['total'] as num?)?.toInt() ?? 0,
        pagina: (r['pagina'] as num?)?.toInt() ?? pagina,
        porPagina: (r['por_pagina'] as num?)?.toInt() ?? porPagina,
        contagem: contagem is Map
            ? {
                for (final s in Severidade.values)
                  s: int.tryParse('${contagem[s.chave] ?? 0}') ?? 0,
              }
            : const {},
      );
    });
  }

  /// Gera o arquivo (`csv` ou `pdf`) com TODOS os alertas do filtro.
  Future<Resposta<Uint8List>> exportarAlertas(
    String formato,
    FiltroAlertas filtro,
  ) {
    return _consultar(() async {
      final bytes = await _api.baixarAlertas(
        formato: formato,
        estoqueId: filtro.estoqueId,
        sensorId: filtro.sensorId,
        severidade: filtro.severidade?.chave,
        status: filtro.status?.chave,
        dataInicial: filtro.dataInicial == null
            ? null
            : dataApi(filtro.dataInicial!),
        dataFinal: filtro.dataFinal == null ? null : dataApi(filtro.dataFinal!),
      );
      return Uint8List.fromList(bytes);
    });
  }

  /// Reconhece um alerta PENDENTE.
  Future<ResultadoOperacao> reconhecerAlerta(int alertaId) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;
    return _executar(() async {
      final r = await _api.reconhecerAlerta(alertaId);
      return _resultado(r, 'Não foi possível reconhecer o alerta.');
    });
  }

  /// Conclui o atendimento. [observacoes] são opcionais.
  Future<ResultadoOperacao> resolverAlerta(
    int alertaId, {
    String observacoes = '',
  }) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;
    return _executar(() async {
      final r = await _api.resolverAlerta(
        alertaId,
        observacoes: observacoes.trim(),
      );
      return _resultado(r, 'Não foi possível resolver o alerta.');
    });
  }

  /// Cria um alerta manualmente (somente administrador): manutenção
  /// programada, aviso da equipe, ocorrência observada etc. [valor] é a
  /// medição, opcional (aceita vírgula decimal).
  Future<ResultadoOperacao> criarAlerta({
    required Sensor? sensor,
    required Severidade? severidade,
    required String mensagem,
    String valor = '',
  }) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;

    final erros = <String>[
      if (sensor == null) 'Selecione o sensor do alerta.',
      if (severidade == null) 'Selecione a gravidade.',
      if (mensagem.trim().length < 3 || mensagem.trim().length > 200)
        'A mensagem deve ter de 3 a 200 caracteres.',
    ];
    if (erros.isNotEmpty) return Future.value(ResultadoOperacao(erros: erros));

    return _executar(() async {
      final r = await _api.criarAlerta(
        sensorId: sensor!.id,
        severidade: severidade!.chave,
        mensagem: mensagem.trim(),
        valor: valor.trim().isEmpty ? null : valor.trim(),
      );
      return _resultado(r, 'Não foi possível criar o alerta.');
    });
  }

  /// Registra uma leitura (somente administrador). Se o valor passar de um
  /// limite do sensor, o SERVIDOR cria o alerta automático — a mensagem
  /// devolvida já informa se isso aconteceu.
  Future<ResultadoOperacao> registrarLeitura({
    required Sensor? sensor,
    required String valor,
  }) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;

    final erros = <String>[
      if (sensor == null) 'Selecione o sensor da leitura.',
      if (valor.trim().isEmpty)
        'Informe o valor da leitura como um número (ex.: 36,5).',
    ];
    if (erros.isNotEmpty) return Future.value(ResultadoOperacao(erros: erros));

    return _executar(() async {
      final r = await _api.registrarLeitura(
        sensorId: sensor!.id,
        valor: valor.trim(),
      );
      final resultado = _resultado(r, 'Não foi possível registrar a leitura.');
      if (!resultado.temErro && r['alerta'] is Map) {
        return ResultadoOperacao(
          mensagem:
              '${resultado.mensagem} Consulte o alerta gerado na listagem de alertas.',
        );
      }
      return resultado;
    });
  }

  // ── Usuários (gestão exclusiva de administradores) ──────────────────────

  List<Usuario> _usuarios = [];
  List<Usuario> get usuarios => List.unmodifiable(_usuarios);

  Future<ResultadoOperacao> carregarUsuarios() {
    final negado = _exigirAdmin();
    if (negado != null) return negado;

    return _executar(() async {
      final r = await _api.listarUsuarios();
      if (r['sucesso'] != true) {
        return ResultadoOperacao(
          erros: _erros(r, 'Erro ao carregar usuários.'),
        );
      }
      _usuarios = (r['usuarios'] as List)
          .map((e) => Usuario.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      notifyListeners();
      return const ResultadoOperacao();
    });
  }

  /// Busca um usuário pelo login. `dados == null` significa "não encontrado"
  /// (diferente de [Resposta.falha], que indica problema de comunicação).
  Future<Resposta<Usuario?>> buscarUsuarioPorLogin(String login) {
    if (!ehAdmin || login.trim().isEmpty) {
      return Future.value(const Resposta.sucesso(null));
    }

    return _consultar<Usuario?>(() async {
      final r = await _api.buscarUsuarioPorLogin(login.trim());
      if (r['sucesso'] == true && r['usuario'] != null) {
        return Usuario.fromJson(Map<String, dynamic>.from(r['usuario'] as Map));
      }
      return null;
    });
  }

  Future<ResultadoOperacao> cadastrarUsuario({
    required String nome,
    required String login,
    required String senha,
    required String confirmar,
    required TipoUsuario tipo,
    required StatusConta status,
    List<int> estoqueIds = const [],
  }) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;

    return _executar(() async {
      final r = await _api.cadastrarUsuario(
        nome: nome.trim(),
        login: login.trim(),
        senha: senha,
        confirmar: confirmar,
        tipo: tipo.chave,
        status: status.chave,
        estoqueIds: estoqueIds,
      );
      final resultado = _resultado(r, 'Não foi possível cadastrar o usuário.');
      if (!resultado.temErro) await carregarUsuarios();
      return resultado;
    });
  }

  Future<ResultadoOperacao> atualizarUsuario({
    required int id,
    required String nome,
    required String login,
    required TipoUsuario tipo,
    required StatusConta status,
    String senha = '',
    String confirmarSenha = '',
    // Nulo preserva os vínculos atuais; lista vazia revoga todos.
    List<int>? estoqueIds,
  }) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;

    return _executar(() async {
      final r = await _api.atualizarUsuario(
        id: id,
        nome: nome.trim(),
        login: login.trim(),
        tipo: tipo.chave,
        status: status.chave,
        senha: senha,
        confirmarSenha: confirmarSenha,
        estoqueIds: estoqueIds,
      );
      final resultado = _resultado(r, 'Não foi possível atualizar o usuário.');

      // Se o administrador editou a PRÓPRIA conta, o cabeçalho precisa refletir.
      if (!resultado.temErro && _usuarioLogado?.id == id) {
        final mudouPerfil = _usuarioLogado!.tipo != tipo;
        _usuarioLogado = _usuarioLogado!.copiar(
          nome: nome.trim(),
          tipo: tipo,
          status: status,
        );
        notifyListeners();
        if (mudouPerfil) _avisarMudancaDeSessao();
      }
      if (!resultado.temErro) await carregarUsuarios();
      return resultado;
    });
  }

  /// Desativa a conta (bloqueia o acesso e preserva o histórico).
  Future<ResultadoOperacao> desativarUsuario(int id) {
    final negado = _exigirAdmin();
    if (negado != null) return negado;
    if (_usuarioLogado?.id == id) {
      return Future.value(
        const ResultadoOperacao(
          erros: ['Você não pode desativar sua própria conta.'],
        ),
      );
    }

    return _executar(() async {
      final r = await _api.desativarUsuario(id);
      final resultado = _resultado(r, 'Não foi possível desativar o usuário.');
      if (!resultado.temErro) await carregarUsuarios();
      return resultado;
    });
  }

  // ── Gráficos e relatórios ───────────────────────────────────────────────

  /// Série de um tipo de medição. Usa `pontos` (um por sensor/intervalo) e NÃO
  /// `labels`/`valores`, que misturariam sensores e estoques diferentes numa
  /// linha só. `lacuna_antes` indica onde NÃO ligar um ponto ao anterior.
  /// Com [dataIni]/[dataFim], consulta o período; sem datas, as últimas [horas].
  Future<Resposta<SerieLeituras>> carregarLeituras(
    TipoSensor tipo, {
    int horas = 24,
    int? estoqueId,
    int? sensorId,
    DateTime? dataIni,
    DateTime? dataFim,
  }) {
    return _consultar(() async {
      final r = await _api.leituras(
        sensor: tipo.chave,
        horas: horas,
        estoqueId: estoqueId,
        sensorId: sensorId,
        dataIni: dataIni == null ? null : dataApi(dataIni),
        dataFim: dataFim == null ? null : dataApi(dataFim),
      );
      if (r['sucesso'] != true) {
        throw ApiException(_erros(r, 'Erro ao carregar leituras.').first);
      }

      final bruto = r['pontos'];
      final pontos = <Leitura>[];
      if (bruto is List) {
        for (final p in bruto) {
          final mapa = Map<String, dynamic>.from(p as Map);
          pontos.add(Leitura.fromJson({'sensor_tipo': tipo.chave, ...mapa}));
        }
      } else {
        // Servidor sem `pontos`: cai no formato antigo (uma linha só).
        final labels = List<String>.from(r['labels'] as List? ?? const []);
        final valores = List<num>.from(r['valores'] as List? ?? const []);
        for (var i = 0; i < labels.length && i < valores.length; i++) {
          pontos.add(
            Leitura(
              sensorTipo: tipo,
              valor: valores[i].toDouble(),
              lidoEm: DateTime.tryParse(labels[i]) ?? DateTime.now(),
            ),
          );
        }
      }

      final janela = r['janela'];
      return SerieLeituras(
        tipo: tipo,
        pontos: pontos,
        total: (r['total'] as num?)?.toInt() ?? pontos.length,
        lacunas: [
          for (final l in (r['lacunas'] as List? ?? []))
            LacunaLeitura.fromJson(Map<String, dynamic>.from(l as Map)),
        ],
        sensoresDesatualizados: [
          for (final id in (r['sensores_desatualizados'] as List? ?? []))
            if (int.tryParse('$id') != null) int.parse('$id'),
        ],
        atuais: [
          for (final a in (r['atuais'] as List? ?? []))
            ValorAtual.fromJson({
              'tipo': tipo.chave,
              ...Map<String, dynamic>.from(a as Map),
            }),
        ],
        janelaInicio: janela is Map
            ? DateTime.tryParse('${janela['inicio']}')
            : null,
        janelaFim: janela is Map ? DateTime.tryParse('${janela['fim']}') : null,
      );
    });
  }

  Future<Resposta<RelatorioResultado>> carregarRelatorio(
    FiltroRelatorio filtro, {
    int pagina = 1,
    int porPagina = 25,
  }) {
    return _consultar(() async {
      final r = await _api.relatorio(
        dataIni: dataApi(filtro.inicio),
        dataFim: dataApi(filtro.fim),
        sensor: filtro.tipo?.chave ?? '',
        valMin: filtro.valorMin?.toString() ?? '',
        valMax: filtro.valorMax?.toString() ?? '',
        estoqueId: filtro.estoqueId,
        sensorId: filtro.sensorId,
        pagina: pagina,
        porPagina: porPagina,
      );
      if (r['sucesso'] != true) {
        throw ApiException(_erros(r, 'Erro ao carregar o relatório.').first);
      }

      final leituras = (r['leituras'] as List)
          .map((e) => Leitura.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return RelatorioResultado(
        leituras: leituras,
        resumo: (r['resumo'] as List)
            .map(
              (e) => ResumoSensor.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        alertas: [
          for (final a in (r['alertas'] as List? ?? []))
            Alerta.fromJson(Map<String, dynamic>.from(a as Map)),
        ],
        total: (r['total'] as num?)?.toInt() ?? leituras.length,
        totalAlertas: (r['total_alertas'] as num?)?.toInt() ?? 0,
        pagina: pagina,
        porPagina: porPagina,
        segundosForaLimites: (r['segundos_fora_limites'] as num?)?.toInt() ?? 0,
      );
    });
  }

  /// Gera o arquivo (`csv` ou `pdf`) com TODOS os registros do filtro.
  Future<Resposta<Uint8List>> exportarRelatorio(
    String formato,
    FiltroRelatorio filtro,
  ) {
    return _consultar(() async {
      final bytes = await _api.baixarRelatorio(
        formato: formato,
        dataIni: dataApi(filtro.inicio),
        dataFim: dataApi(filtro.fim),
        sensor: filtro.tipo?.chave ?? '',
        valMin: filtro.valorMin?.toString() ?? '',
        valMax: filtro.valorMax?.toString() ?? '',
        estoqueId: filtro.estoqueId,
        sensorId: filtro.sensorId,
      );
      return Uint8List.fromList(bytes);
    });
  }

  // ── Conta (Configurações pessoais) ──────────────────────────────────────

  /// Recarrega a conta (nome, foto, tema, data de criação) e aplica o tema.
  Future<Resposta<Usuario>> carregarConta() {
    return _consultar<Usuario>(() async {
      final r = await _api.conta();
      if (r['sucesso'] != true) {
        throw ApiException(_erros(r, 'Erro ao carregar a conta.').first);
      }
      final conta = Usuario.fromJson(
        Map<String, dynamic>.from(r['usuario'] as Map),
      );
      if (_usuarioLogado != null) {
        _usuarioLogado = conta;
        notifyListeners();
      }
      aoCarregarTemaDaConta?.call(conta.tema);
      return conta;
    });
  }

  /// Salva o tema na conta (vale em qualquer aparelho em que o usuário entrar).
  Future<ResultadoOperacao> salvarTemaDaConta(String tema) {
    return _executar(() async {
      final r = await _api.salvarTema(tema);
      final resultado = _resultado(r, 'Não foi possível salvar o tema.');
      if (!resultado.temErro && _usuarioLogado != null) {
        _usuarioLogado = _usuarioLogado!.copiar(tema: tema);
      }
      return resultado;
    });
  }

  /// "Salvar alterações" das Configurações pessoais: nome, senha (opcional)
  /// e foto (opcional), numa única gravação.
  Future<ResultadoOperacao> salvarConta({
    required String nome,
    String senhaAtual = '',
    String senha = '',
    String confirmarSenha = '',
    List<int>? foto,
    String? nomeArquivoFoto,
    bool removerFoto = false,
  }) {
    final trocandoSenha = senha.isNotEmpty || confirmarSenha.isNotEmpty;
    final erros = <String>[
      if (nome.trim().length < 3) 'Informe seu nome completo.',
      if (trocandoSenha && senhaAtual.isEmpty) 'Informe a senha atual.',
      if (trocandoSenha && senha != confirmarSenha) 'As senhas não coincidem.',
      if (foto != null && foto.length > 2 * 1024 * 1024)
        'Envie uma imagem JPG ou PNG de até 2 MB.',
    ];
    if (erros.isNotEmpty) return Future.value(ResultadoOperacao(erros: erros));

    return _executar(() async {
      final r = await _api.salvarConta(
        nome: nome.trim(),
        senhaAtual: senhaAtual,
        senha: senha,
        confirmarSenha: confirmarSenha,
        foto: foto,
        nomeArquivoFoto: nomeArquivoFoto,
        removerFoto: removerFoto,
      );
      final resultado = _resultado(r, 'Não foi possível salvar as alterações.');
      if (!resultado.temErro) await carregarConta();
      return resultado;
    });
  }
}
