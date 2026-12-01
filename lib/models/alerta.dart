import 'sensor.dart';

/// Gravidade de um alerta (ENUM `alertas.severidade`).
enum Severidade {
  critico('critico', 'Crítico'),
  atencao('atencao', 'Atenção'),
  info('info', 'Informativo');

  final String chave;
  final String label;

  const Severidade(this.chave, this.label);

  static Severidade porChave(String? chave) {
    return Severidade.values.firstWhere(
      (s) => s.chave == chave,
      orElse: () => Severidade.info,
    );
  }
}

/// Ciclo de vida de um alerta (`alertas.status`).
///
/// pendente → reconhecido → normalizado (automático, ao chegar valor normal)
/// → resolvido (registra responsável, horário e observações).
enum StatusAlerta {
  pendente('pendente', 'Pendente'),
  reconhecido('reconhecido', 'Reconhecido'),
  normalizado('normalizado', 'Normalizado'),
  resolvido('resolvido', 'Resolvido');

  final String chave;
  final String label;

  const StatusAlerta(this.chave, this.label);

  static StatusAlerta porChave(String? chave) {
    return StatusAlerta.values.firstWhere(
      (s) => s.chave == chave,
      orElse: () => StatusAlerta.pendente,
    );
  }
}

/// Alertas resolvidos são excluídos automaticamente pelo sistema web
/// `diasParaExclusao` dias depois da resolução (`AlertaModel::DIAS_PARA_EXCLUSAO`).
const int diasParaExclusaoDeAlertas = 30;

/// A partir de quantos dias antes da exclusão o aviso aparece no cartão.
const int diasAvisoExclusaoDeAlertas = 7;

bool _verdadeiro(Object? v) => v == true || v == 1 || v == '1';
double? _numero(Object? v) =>
    v == null ? null : double.tryParse('$v'.replaceAll(',', '.'));
DateTime? _data(Object? v) => v == null ? null : DateTime.tryParse('$v');

/// Alerta gerado por um sensor (linha da tabela `alertas`).
/// O tipo e o nome do sensor vêm do JOIN feito pela API.
class Alerta {
  final int id;
  final int sensorId;
  final TipoSensor sensorTipo;
  final String? sensorNome;
  final Severidade severidade;
  final String mensagem;

  /// Valor registrado (nulo em alertas manuais sem leitura).
  final double? valor;

  /// Limite ultrapassado pela leitura (só em alertas automáticos).
  final double? limiteUltrapassado;
  final bool resolvido;
  final DateTime criadoEm;
  final StatusAlerta status;
  final int estoqueId;
  final String? estoqueNome;
  final bool automatico;
  final String? reconhecidoPor;
  final DateTime? reconhecidoEm;
  final DateTime? normalizadoEm;
  final String? resolvidoPor;
  final DateTime? resolvidoEm;
  final String? observacoes;

  /// Ainda exige atenção da equipe (pendente ou apenas reconhecido).
  bool get emAberto =>
      status == StatusAlerta.pendente || status == StatusAlerta.reconhecido;

  /// Crítico ainda sem nenhum atendimento: "Requer atenção imediata".
  bool get criticoPendente =>
      severidade == Severidade.critico && status == StatusAlerta.pendente;

  const Alerta({
    required this.id,
    this.sensorId = 0,
    required this.sensorTipo,
    this.sensorNome,
    required this.severidade,
    required this.mensagem,
    this.valor,
    this.limiteUltrapassado,
    this.resolvido = false,
    required this.criadoEm,
    this.status = StatusAlerta.pendente,
    this.estoqueId = 0,
    this.estoqueNome,
    this.automatico = false,
    this.reconhecidoPor,
    this.reconhecidoEm,
    this.normalizadoEm,
    this.resolvidoPor,
    this.resolvidoEm,
    this.observacoes,
  });

  /// Dias que faltam para a exclusão automática (nulo = ainda não resolvido),
  /// com a mesma regra de `AlertaModel::diasParaExclusao` no servidor.
  int? diasParaExclusao([DateTime? agora]) {
    if (!resolvido) return null;
    final base = resolvidoEm ?? criadoEm;
    final limite = base.add(const Duration(days: diasParaExclusaoDeAlertas));
    final restante = limite.difference(agora ?? DateTime.now()).inSeconds;
    if (restante <= 0) return 0;
    return (restante / 86400).ceil();
  }

  factory Alerta.fromJson(Map<String, dynamic> json) {
    final resolvido = _verdadeiro(json['resolvido']);
    return Alerta(
      id: int.parse(json['id'].toString()),
      sensorId: int.tryParse('${json['sensor_id'] ?? 0}') ?? 0,
      sensorTipo: TipoSensor.porChave(json['sensor_tipo'] as String?),
      sensorNome: json['sensor_nome'] as String?,
      severidade: Severidade.porChave(json['severidade'] as String?),
      mensagem: '${json['mensagem'] ?? ''}',
      valor: _numero(json['valor']),
      limiteUltrapassado: _numero(json['limite_ultrapassado']),
      resolvido: resolvido,
      criadoEm: _data(json['criado_em']) ?? DateTime.now(),
      // Sem `status` (servidor antigo), deriva do campo legado `resolvido`.
      status: json['status'] != null
          ? StatusAlerta.porChave(json['status'] as String?)
          : (resolvido ? StatusAlerta.resolvido : StatusAlerta.pendente),
      estoqueId: int.tryParse('${json['estoque_id'] ?? 0}') ?? 0,
      estoqueNome: json['estoque_nome'] as String?,
      automatico: _verdadeiro(json['automatico']),
      reconhecidoPor: json['reconhecido_nome'] as String?,
      reconhecidoEm: _data(json['reconhecido_em']),
      normalizadoEm: _data(json['normalizado_em']),
      resolvidoPor: json['resolvido_nome'] as String?,
      resolvidoEm: _data(json['resolvido_em']),
      observacoes: (json['observacoes'] as String?)?.trim().isEmpty ?? true
          ? null
          : json['observacoes'] as String,
    );
  }
}

/// Uma página da lista de alertas (api/alertas.php), com as contagens de
/// alertas ATIVOS por gravidade calculadas sobre a consulta inteira.
class PaginaAlertas {
  final List<Alerta> alertas;
  final int total;
  final int pagina;
  final int porPagina;
  final Map<Severidade, int> contagem;

  const PaginaAlertas({
    required this.alertas,
    required this.total,
    this.pagina = 1,
    this.porPagina = 50,
    this.contagem = const {},
  });

  int get totalPaginas => total == 0 ? 1 : (total / porPagina).ceil();

  static const vazia = PaginaAlertas(alertas: [], total: 0);
}

/// Limites GENÉRICOS de partida de um tipo de sensor (`limites` em
/// api/alertas.php, definidos em AlertaModel::LIMITES). Os limites que valem
/// de fato são os configurados em cada sensor.
class LimitesSensor {
  /// O valor fica ABAIXO destes números → alerta da severidade correspondente.
  final Map<Severidade, double> minimos;

  /// O valor fica ACIMA destes números → alerta da severidade correspondente.
  final Map<Severidade, double> maximos;

  const LimitesSensor({this.minimos = const {}, this.maximos = const {}});

  factory LimitesSensor.fromJson(Map<String, dynamic> json) {
    Map<Severidade, double> faixa(Object? bruto) {
      if (bruto is! Map) return const {};
      return {
        for (final e in bruto.entries)
          if (double.tryParse('${e.value}') != null)
            Severidade.porChave('${e.key}'): double.parse('${e.value}'),
      };
    }

    return LimitesSensor(
      minimos: faixa(json['min']),
      maximos: faixa(json['max']),
    );
  }

  /// Texto do limite de uma severidade, ex.: "acima de 30 °C" ou
  /// "abaixo de 35% ou acima de 80%". Devolve "—" se não houver limite.
  String faixa(Severidade severidade, TipoSensor tipo) {
    final partes = <String>[
      if (minimos[severidade] != null)
        'abaixo de ${formatarLimite(minimos[severidade]!, tipo.unidade)}',
      if (maximos[severidade] != null)
        'acima de ${formatarLimite(maximos[severidade]!, tipo.unidade)}',
    ];
    return partes.isEmpty ? '—' : partes.join(' ou ');
  }

  /// Número + unidade, como nas mensagens do servidor: "35 °C", "35%", "índice 8".
  static String formatarLimite(double numero, String unidade) =>
      formatarComUnidade(numero, unidade);
}
