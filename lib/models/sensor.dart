import 'package:intl/intl.dart';

/// Tipos de sensor suportados pelo sistema, com rótulo de exibição e unidade.
///
/// As chaves (`temperatura`, `qualidade_ar`...) são as mesmas gravadas no
/// ENUM `sensores.tipo` do banco e devolvidas pela API — e a lista é a mesma de
/// `SensorModel::TIPOS` no sistema web (pressão e ruído foram removidos lá).
enum TipoSensor {
  temperatura('temperatura', 'Temperatura', '°C'),
  umidade('umidade', 'Umidade', '%'),
  qualidadeAr('qualidade_ar', 'Qualidade do ar', 'AQI'),
  uv('uv', 'UV', 'índice');

  final String chave;
  final String label;
  final String unidade;

  const TipoSensor(this.chave, this.label, this.unidade);

  /// Ex.: "Temperatura (°C)" — usado em seletores e relatórios.
  String get rotuloComUnidade => '$label ($unidade)';

  /// Converte a chave vinda da API; chaves desconhecidas viram temperatura
  /// (o mesmo que `LeituraModel::normalizarSensor` faz no servidor).
  static TipoSensor porChave(String? chave) {
    return TipoSensor.values.firstWhere(
      (t) => t.chave == chave,
      orElse: () => TipoSensor.temperatura,
    );
  }
}

/// Situação cadastral de um sensor (ENUM `sensores.status`).
enum StatusSensor {
  ativo('ativo', 'Ativo'),
  inativo('inativo', 'Inativo');

  final String chave;
  final String label;

  const StatusSensor(this.chave, this.label);

  static StatusSensor porChave(String? chave) {
    return StatusSensor.values.firstWhere(
      (s) => s.chave == chave,
      orElse: () => StatusSensor.ativo,
    );
  }
}

/// Rótulo da comunicação de um sensor, como nas telas web.
String rotuloComunicacao(String comunicacao) => switch (comunicacao) {
  'online' => 'Online',
  'inativo' => 'Inativo',
  _ => 'Sem comunicação',
};

/// Rótulo da origem de uma leitura (`LeituraModel::ORIGENS` no web).
String rotuloOrigem(String? origem) => switch (origem) {
  'sensor' => 'Sensor/gateway',
  'manual' => 'Registro manual',
  'demonstracao' => 'Demonstração',
  _ => 'Origem não informada',
};

/// Rótulo da situação ambiental de uma leitura.
String rotuloSituacao(String? situacao) => switch (situacao) {
  'critico' => 'Crítico',
  'atencao' => 'Atenção',
  'normal' => 'Normal',
  _ => 'Sem leitura',
};

double? _numero(Object? v) {
  if (v == null || '$v'.isEmpty) return null;
  return double.tryParse('$v'.replaceAll(',', '.'));
}

/// Número no formato brasileiro, sem zeros desnecessários: 6.0 → "6"; 6.25 → "6,25".
String formatarNumero(num valor, {int casas = 2}) {
  final padrao = casas <= 0 ? '#,##0' : '#,##0.${'#' * casas}';
  return NumberFormat(padrao, 'pt_BR').format(valor);
}

/// Valor com a unidade do tipo: "6,6 °C", "74,8%", "índice 8", "40 AQI".
String formatarComUnidade(num valor, String unidade) {
  final texto = formatarNumero(valor);
  return switch (unidade) {
    '%' => '$texto%',
    'índice' => 'índice $texto',
    '' => texto,
    _ => '$texto $unidade',
  };
}

/// Limites de um sensor: valores iguais ao limite NÃO o ultrapassam.
/// Ordem esperada: críticoMín ≤ atençãoMín ≤ atençãoMáx ≤ críticoMáx
/// (qualquer um pode ser nulo).
class LimitesDoSensor {
  final double? criticoMin;
  final double? atencaoMin;
  final double? atencaoMax;
  final double? criticoMax;

  const LimitesDoSensor({
    this.criticoMin,
    this.atencaoMin,
    this.atencaoMax,
    this.criticoMax,
  });

  bool get definidos =>
      criticoMin != null ||
      atencaoMin != null ||
      atencaoMax != null ||
      criticoMax != null;

  factory LimitesDoSensor.fromJson(Map<String, dynamic> json) =>
      LimitesDoSensor(
        criticoMin: _numero(json['limite_critico_min']),
        atencaoMin: _numero(json['limite_atencao_min']),
        atencaoMax: _numero(json['limite_atencao_max']),
        criticoMax: _numero(json['limite_critico_max']),
      );

  /// Os preenchidos precisam seguir a ordem crescente. Devolve a mensagem de
  /// erro ou nulo se estiver tudo certo (a API valida de novo no servidor).
  String? validar() {
    final ordem = <MapEntry<String, double?>>[
      MapEntry('crítico inferior', criticoMin),
      MapEntry('atenção inferior', atencaoMin),
      MapEntry('atenção superior', atencaoMax),
      MapEntry('crítico superior', criticoMax),
    ].where((e) => e.value != null).toList();
    for (var i = 1; i < ordem.length; i++) {
      if (ordem[i].value! < ordem[i - 1].value!) {
        return 'Os limites devem seguir a ordem crescente: '
            '${ordem[i].key} não pode ser menor que ${ordem[i - 1].key}.';
      }
    }
    return null;
  }

  /// Faixa de um nível, como no monitoramento web: "1 a 6 °C", "até 32 °C",
  /// "a partir de 20%" ou nulo (nível não configurado).
  String? faixa({required bool critico, required String unidade}) {
    final min = critico ? criticoMin : atencaoMin;
    final max = critico ? criticoMax : atencaoMax;
    if (min == null && max == null) return null;
    if (min != null && max != null) {
      return '${formatarNumero(min)} a ${formatarComUnidade(max, unidade)}';
    }
    if (max != null) return 'até ${formatarComUnidade(max, unidade)}';
    return 'a partir de ${formatarComUnidade(min!, unidade)}';
  }

  /// "Atenção: 1 a 6 °C · Crítico: -2 a 8 °C" (ou nulo sem limites).
  String? resumo(String unidade) {
    final partes = [
      if (faixa(critico: false, unidade: unidade) case final a?) 'Atenção: $a',
      if (faixa(critico: true, unidade: unidade) case final c?) 'Crítico: $c',
    ];
    return partes.isEmpty ? null : partes.join(' · ');
  }

  /// Texto de um nível na tabela "Limites dos alertas automáticos":
  /// "abaixo de 1 °C ou acima de 6 °C", ou "Não configurado".
  String descricaoNivel({required bool critico, required String unidade}) {
    final min = critico ? criticoMin : atencaoMin;
    final max = critico ? criticoMax : atencaoMax;
    final partes = [
      if (min != null) 'abaixo de ${formatarComUnidade(min, unidade)}',
      if (max != null) 'acima de ${formatarComUnidade(max, unidade)}',
    ];
    return partes.isEmpty ? 'Não configurado' : partes.join(' ou ');
  }

  /// Corpo da requisição: chaves sempre presentes (nulo limpa o limite).
  Map<String, dynamic> paraApi() => {
    'limite_critico_min': criticoMin,
    'limite_atencao_min': atencaoMin,
    'limite_atencao_max': atencaoMax,
    'limite_critico_max': criticoMax,
  };
}

/// Sensor cadastrado (linha da tabela `sensores`, com o estoque a que pertence).
class Sensor {
  final int id;
  final String nome;
  final TipoSensor tipo;
  final String? localizacao;
  final StatusSensor status;
  final DateTime criadoEm;

  /// Estoque do sensor (obrigatório no cadastro desde o ÁKRON 2).
  final int estoqueId;
  final String? estoqueNome;

  /// Situação cadastral do estoque (`ativo`/`inativo`).
  final String? estoqueStatus;

  /// Prazo (em segundos, 1 a 86400) para considerar o sensor sem comunicação.
  final int intervaloComunicacao;
  final LimitesDoSensor limites;

  /// `online`, `sem_comunicacao` ou `inativo`.
  final String comunicacao;
  final double? ultimoValor;
  final DateTime? ultimaLeitura;

  Sensor({
    required this.id,
    required this.nome,
    required this.tipo,
    this.localizacao,
    this.status = StatusSensor.ativo,
    DateTime? criadoEm,
    this.estoqueId = 0,
    this.estoqueNome,
    this.estoqueStatus,
    this.intervaloComunicacao = 300,
    this.limites = const LimitesDoSensor(),
    this.comunicacao = 'sem_comunicacao',
    this.ultimoValor,
    this.ultimaLeitura,
  }) : criadoEm = criadoEm ?? DateTime.now();

  bool get online => comunicacao == 'online';
  bool get ativo => status == StatusSensor.ativo;

  /// Há uma leitura, mas o sensor ativo passou do prazo de comunicação.
  bool get leituraDesatualizada => ultimoValor != null && ativo && !online;

  // Igualdade por id: seletores comparam o item escolhido com a lista recarregada.
  @override
  bool operator ==(Object other) => other is Sensor && other.id == id;

  @override
  int get hashCode => id.hashCode;

  factory Sensor.fromJson(Map<String, dynamic> json) {
    return Sensor(
      id: int.parse(json['id'].toString()),
      nome: '${json['nome'] ?? ''}',
      tipo: TipoSensor.porChave(json['tipo'] as String?),
      localizacao: (json['localizacao'] as String?)?.trim().isEmpty ?? true
          ? null
          : json['localizacao'] as String,
      status: StatusSensor.porChave(json['status'] as String?),
      criadoEm:
          DateTime.tryParse(json['criado_em']?.toString() ?? '') ??
          DateTime.now(),
      estoqueId: int.tryParse('${json['estoque_id'] ?? 0}') ?? 0,
      estoqueNome: json['estoque_nome'] as String?,
      estoqueStatus: json['estoque_status'] as String?,
      intervaloComunicacao:
          int.tryParse('${json['intervalo_comunicacao'] ?? 300}') ?? 300,
      limites: LimitesDoSensor.fromJson(json),
      comunicacao: '${json['comunicacao'] ?? 'sem_comunicacao'}',
      ultimoValor: _numero(json['ultimo_valor']),
      ultimaLeitura: DateTime.tryParse('${json['ultima_leitura'] ?? ''}'),
    );
  }
}
