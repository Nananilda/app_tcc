import 'package:app_tcc/models/alerta.dart';
import 'package:app_tcc/models/estoque.dart';
import 'package:app_tcc/models/leitura.dart';
import 'package:app_tcc/models/painel.dart';
import 'package:app_tcc/models/sensor.dart';
import 'package:app_tcc/models/usuario.dart';
import 'package:flutter_test/flutter_test.dart';

/// Leitura do JSON da API (formato real do sistema web): números como texto,
/// campos ausentes e valores desconhecidos não podem derrubar o app.
void main() {
  group('TipoSensor', () {
    test('são os quatro tipos do sistema web, com unidades', () {
      expect(TipoSensor.values.map((t) => t.chave), [
        'temperatura',
        'umidade',
        'qualidade_ar',
        'uv',
      ]);
      expect(TipoSensor.qualidadeAr.rotuloComUnidade, 'Qualidade do ar (AQI)');
      expect(TipoSensor.uv.unidade, 'índice');
    });

    test('tipo desconhecido ou removido (pressão, ruído) vira temperatura', () {
      expect(TipoSensor.porChave('pressao'), TipoSensor.temperatura);
      expect(TipoSensor.porChave('ruido'), TipoSensor.temperatura);
      expect(TipoSensor.porChave(null), TipoSensor.temperatura);
    });
  });

  group('formatação', () {
    test('números e unidades no padrão brasileiro', () {
      expect(formatarNumero(6.0), '6');
      expect(formatarNumero(18.41), '18,41');
      expect(formatarComUnidade(6.6, '°C'), '6,6 °C');
      expect(formatarComUnidade(74.8, '%'), '74,8%');
      expect(formatarComUnidade(8, 'índice'), 'índice 8');
      expect(formatarComUnidade(40, 'AQI'), '40 AQI');
    });

    test('rótulos de comunicação, origem e situação', () {
      expect(rotuloComunicacao('online'), 'Online');
      expect(rotuloComunicacao('sem_comunicacao'), 'Sem comunicação');
      expect(rotuloOrigem('demonstracao'), 'Demonstração');
      expect(rotuloOrigem(null), 'Origem não informada');
      expect(rotuloSituacao('atencao'), 'Atenção');
    });
  });

  group('LimitesDoSensor', () {
    const limites = LimitesDoSensor(
      criticoMin: -2,
      atencaoMin: 1,
      atencaoMax: 6,
      criticoMax: 8,
    );

    test('lê os limites da API (texto) e monta as faixas', () {
      final l = LimitesDoSensor.fromJson({
        'limite_atencao_min': null,
        'limite_atencao_max': '32.00',
        'limite_critico_min': null,
        'limite_critico_max': '38.00',
      });
      expect(l.atencaoMax, 32);
      expect(l.resumo('°C'), 'Atenção: até 32 °C · Crítico: até 38 °C');
      expect(limites.resumo('°C'), 'Atenção: 1 a 6 °C · Crítico: -2 a 8 °C');
      expect(const LimitesDoSensor().resumo('°C'), isNull);
    });

    test('descreve cada nível como na tabela de limites do web', () {
      expect(
        limites.descricaoNivel(critico: false, unidade: '°C'),
        'abaixo de 1 °C ou acima de 6 °C',
      );
      expect(
        const LimitesDoSensor().descricaoNivel(critico: true, unidade: '%'),
        'Não configurado',
      );
    });

    test('valida a ordem crescente', () {
      expect(limites.validar(), isNull);
      expect(
        const LimitesDoSensor(atencaoMax: 10, criticoMax: 5).validar(),
        contains('crítico superior'),
      );
    });
  });

  group('Sensor', () {
    test('lê o formato de api/sensores.php', () {
      final s = Sensor.fromJson({
        'id': '7',
        'nome': 'Qualidade do ar – Doca',
        'tipo': 'qualidade_ar',
        'localizacao': '',
        'status': 'ativo',
        'estoque_id': 3,
        'estoque_nome': 'Almoxarifado Central',
        'intervalo_comunicacao': 900,
        'limite_atencao_max': '100.00',
        'ultimo_valor': '40.00',
        'ultima_leitura': '2026-11-30 19:04:44',
        'comunicacao': 'sem_comunicacao',
      });
      expect(s.id, 7);
      expect(s.tipo, TipoSensor.qualidadeAr);
      expect(s.localizacao, isNull, reason: 'texto vazio = não informada');
      expect(s.ultimoValor, 40);
      expect(s.leituraDesatualizada, isTrue);
      expect(s.limites.atencaoMax, 100);
    });
  });

  group('Alerta', () {
    test('lê o ciclo completo do atendimento', () {
      final a = Alerta.fromJson({
        'id': 4,
        'sensor_id': 8,
        'severidade': 'critico',
        'mensagem': 'Temperatura acima do limite crítico de 32 °C',
        'valor': 34.0,
        'limite_ultrapassado': 32.0,
        'resolvido': true,
        'criado_em': '2026-11-29 17:14:44',
        'status': 'resolvido',
        'reconhecido_em': '2026-11-29 17:38:44',
        'resolvido_em': '2026-11-29 18:44:44',
        'normalizado_em': null,
        'observacoes': 'Climatização restabelecida.',
        'automatico': true,
        'sensor_tipo': 'temperatura',
        'sensor_nome': 'Temperatura – Rack 1',
        'estoque_nome': 'Sala de Servidores',
        'reconhecido_nome': 'Marina Costa',
        'resolvido_nome': 'Marina Costa',
      });
      expect(a.severidade, Severidade.critico);
      expect(a.status, StatusAlerta.resolvido);
      expect(a.limiteUltrapassado, 32);
      expect(a.reconhecidoPor, 'Marina Costa');
      expect(a.normalizadoEm, isNull);
      expect(a.emAberto, isFalse);
    });

    test('sem `status` (servidor antigo), deriva do campo `resolvido`', () {
      final a = Alerta.fromJson({
        'id': 1,
        'severidade': 'atencao',
        'mensagem': 'x',
        'resolvido': '0',
        'criado_em': '2026-10-09 10:00:00',
      });
      expect(a.status, StatusAlerta.pendente);
      expect(a.emAberto, isTrue);
    });

    test('exclusão automática 30 dias após a resolução', () {
      final resolvido = Alerta(
        id: 1,
        sensorTipo: TipoSensor.temperatura,
        severidade: Severidade.info,
        mensagem: 'x',
        resolvido: true,
        status: StatusAlerta.resolvido,
        criadoEm: DateTime(2026, 10, 1),
        resolvidoEm: DateTime(2026, 10, 2, 12),
      );
      expect(resolvido.diasParaExclusao(DateTime(2026, 10, 27, 12)), 5);
      expect(resolvido.diasParaExclusao(DateTime(2026, 12, 1)), 0);
      final pendente = Alerta(
        id: 2,
        sensorTipo: TipoSensor.temperatura,
        severidade: Severidade.critico,
        mensagem: 'x',
        criadoEm: DateTime(2026, 10, 1),
      );
      expect(pendente.diasParaExclusao(), isNull);
      expect(pendente.criticoPendente, isTrue);
    });

    test('página de alertas calcula o total de páginas', () {
      const p = PaginaAlertas(alertas: [], total: 21, porPagina: 10);
      expect(p.totalPaginas, 3);
      expect(PaginaAlertas.vazia.totalPaginas, 1);
    });
  });

  group('Estoque', () {
    test('três estados independentes e marca de demonstração', () {
      final e = Estoque.fromJson({
        'id': 1,
        'nome': 'Câmara Fria 01',
        'status': 'ativo',
        'demonstracao': 1,
        'condicao_ambiental': 'atencao',
        'comunicacao_estado': 'parcial',
        'comunicacao_rotulo': 'Comunicação parcial',
        'sensores_ativos': 2,
        'sensores_avaliados': 1,
        'sensores_sem_comunicacao_nomes': ['Umidade – Sala 3'],
      });
      expect(e.condicao, CondicaoAmbiental.atencao);
      expect(e.comunicacao, EstadoComunicacao.parcial);
      expect(e.comunicacaoTexto, 'Comunicação parcial');
      expect(e.demonstracao, isTrue);
      expect(e.sensoresAvaliados, 1);
      expect(e.sensoresSemComunicacaoNomes, ['Umidade – Sala 3']);
    });

    test('valores desconhecidos não viram "Normal"', () {
      final e = Estoque.fromJson({'id': 2, 'nome': 'X'});
      expect(e.condicao, CondicaoAmbiental.indisponivel);
      expect(e.comunicacao, EstadoComunicacao.semSensores);
    });
  });

  group('Usuario', () {
    test('lê foto, administrador principal, tema e estoques', () {
      final u = Usuario.fromJson({
        'id': 1,
        'nome': 'Administrador',
        'login': 'admin',
        'tipo': 'admin',
        'status': 'ativo',
        'tema': 'escuro',
        'foto':
            'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAFElEQVR4nGP0z25lwAaYsIoOWgkA/YwB',
        'administrador_principal': 1,
        'estoque_ids': ['2', 3],
      });
      expect(u.ehAdmin, isTrue);
      expect(u.tipo.label, 'Administrador');
      expect(u.administradorPrincipal, isTrue);
      expect(u.tema, 'escuro');
      expect(u.foto, isNotNull);
      expect(u.estoqueIds, [2, 3]);
      expect(u.inicial, 'A');
    });

    test('perfil comum é "Usuário", como no web', () {
      expect(TipoUsuario.usuario.label, 'Usuário');
      final u = Usuario.fromJson({
        'id': 2,
        'nome': 'ana',
        'login': 'ana',
        'tipo': 'usuario',
        'status': 'inativo',
        'foto': '',
      });
      expect(u.foto, isNull);
      expect(u.ativo, isFalse);
      expect(u.copiar(nome: 'Ana Souza').nome, 'Ana Souza');
    });
  });

  group('Painel e leituras', () {
    test('resumo do painel com leituras atuais e alertas recentes', () {
      final r = ResumoPainel.fromJson({
        'estoques_total': 6,
        'sensores_online': '6',
        'sensores_ativos': 9,
        'sensores_total': 10,
        'alertas_pendentes': 3,
        'estoques_irregulares': 1,
        'estoques_comunicacao': 2,
        'ultima_atualizacao': '2026-11-30 19:04:44',
        'atuais': [
          {
            'id': 1,
            'nome': 'Temperatura – Câmara 01',
            'tipo': 'temperatura',
            'estoque_id': 1,
            'estoque_nome': 'Câmara Fria 01',
            'ultimo_valor': 6.6,
            'lido_em': '2026-11-30 19:04:44',
            'comunicacao': 'online',
            'situacao_ambiental': 'atencao',
            'ultima_origem': 'demonstracao',
            'limite_atencao_max': '6.00',
          },
        ],
        'alertas_recentes': [
          {
            'id': 2,
            'mensagem': 'x',
            'severidade': 'atencao',
            'status': 'pendente',
          },
        ],
      });
      expect(r.sensoresOnline, 6);
      expect(r.ultimaLeitura, DateTime(2026, 11, 30, 19, 4, 44));
      expect(r.atuais.single.limites.atencaoMax, 6);
      expect(r.atuais.single.origem, 'demonstracao');
      expect(r.alertasRecentes.single.id, 2);
    });

    test('pontos de série: média de intervalo e lacuna', () {
      final l = Leitura.fromJson({
        'sensor_id': 1,
        'sensor_tipo': 'temperatura',
        'valor': 3.2,
        'lido_em': '2026-11-29 19:24:44',
        'amostras': 4,
        'lacuna_antes': true,
        'limite_critico_max': '8.00',
      });
      expect(l.media, isTrue);
      expect(l.lacunaAntes, isTrue);
      expect(l.limites.criticoMax, 8);
    });

    test('resumo estatístico aceita números como texto', () {
      final r = ResumoSensor.fromJson({
        'sensor_tipo': 'umidade',
        'total': '998',
        'media': '58.91',
        'minimo': 42.5,
        'maximo': '79.6',
      });
      expect(r.tipo, TipoSensor.umidade);
      expect(r.total, 998);
      expect(r.foraLimites, 0);
    });
  });
}
