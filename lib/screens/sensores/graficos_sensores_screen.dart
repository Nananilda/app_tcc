import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/estoque.dart';
import '../../models/leitura.dart';
import '../../models/painel.dart';
import '../../models/sensor.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_selecao.dart';
import '../../widgets/campos.dart';
import '../../widgets/cartao_leitura_atual.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/grade.dart';
import '../../widgets/grafico_serie.dart';
import '../../widgets/section_card.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';

/// Janelas sem datas (horas → rótulo), as mesmas do web.
const janelasDeHoras = <int, String>{
  6: '6 h',
  12: '12 h',
  24: '24 h',
  48: '48 h',
  168: '7 dias',
};

/// Monitoramento ("Gráficos de sensores") — equivale a graficos_sensores.php:
/// leituras atuais de cada sensor e um gráfico por tipo de medição, com
/// filtros combinados. Atualiza a cada 15 s.
class GraficosSensoresScreen extends StatefulWidget {
  const GraficosSensoresScreen({super.key, this.estoqueId, this.sensorId});

  /// Filtros iniciais (vindos dos detalhes de um estoque ou sensor).
  final int? estoqueId;
  final int? sensorId;

  @override
  State<GraficosSensoresScreen> createState() => _GraficosSensoresScreenState();
}

class _GraficosSensoresScreenState extends State<GraficosSensoresScreen> {
  // Filtros em edição (aplicados ao tocar em "Aplicar filtros").
  int? _estoqueId;
  int? _sensorId;
  TipoSensor? _tipo;
  DateTime? _dataIni;
  DateTime? _dataFim;
  int _horas = 24;

  // Filtros em vigor.
  late _Filtro _filtro;

  Map<TipoSensor, SerieLeituras> _series = {};
  List<ValorAtual> _atuais = [];
  final Set<TipoSensor> _ocultos = {};
  final Set<TipoSensor> _recolhidos = {};
  String? _erro;
  bool _carregando = true;
  Timer? _timer;
  int _consulta = 0;

  @override
  void initState() {
    super.initState();
    _estoqueId = widget.estoqueId;
    _sensorId = widget.sensorId;
    _filtro = _Filtro(
      estoqueId: _estoqueId,
      sensorId: _sensorId,
      horas: _horas,
    );
    final app = context.read<AppState>();
    app.carregarEstoques();
    app.carregarSensores();
    _atualizar();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _atualizar());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _atualizar() async {
    final minha = ++_consulta;
    final app = context.read<AppState>();
    final f = _filtro;
    final tipos = f.tipo == null ? TipoSensor.values : [f.tipo!];

    final respostas = await Future.wait([
      for (final t in tipos)
        app.carregarLeituras(
          t,
          horas: f.horas,
          estoqueId: f.estoqueId,
          sensorId: f.sensorId,
          dataIni: f.dataIni,
          dataFim: f.dataFim,
        ),
    ]);
    final resumo = await app.carregarResumo(estoqueId: f.estoqueId);
    if (!mounted || minha != _consulta) return; // há consulta mais nova

    final series = <TipoSensor, SerieLeituras>{};
    String? erro;
    for (var i = 0; i < tipos.length; i++) {
      final r = respostas[i];
      if (r.ok) {
        series[tipos[i]] = r.dados!;
      } else {
        erro ??= r.erro;
      }
    }
    setState(() {
      _series = series;
      if (resumo.ok) {
        _atuais = resumo.dados!.atuais
            .where((a) => f.sensorId == null || a.sensorId == f.sensorId)
            .where((a) => f.tipo == null || a.tipo == f.tipo)
            .toList();
      }
      _erro = erro ?? resumo.erro;
      _carregando = false;
    });
  }

  void _aplicar() {
    if (_dataIni != null && _dataFim != null && _dataIni!.isAfter(_dataFim!)) {
      setState(() => _erro = 'A data final deve ser posterior à inicial.');
      return;
    }
    setState(() {
      _filtro = _Filtro(
        estoqueId: _estoqueId,
        sensorId: _sensorId,
        tipo: _tipo,
        dataIni: _dataIni,
        dataFim: _dataFim,
        horas: _horas,
      );
      _carregando = true;
    });
    _atualizar();
  }

  void _limpar() {
    setState(() {
      _estoqueId = null;
      _sensorId = null;
      _tipo = null;
      _dataIni = null;
      _dataFim = null;
      _horas = 24;
    });
    _aplicar();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final estoques = app.estoques;
    final sensores = app.sensores
        .where((s) => _estoqueId == null || s.estoqueId == _estoqueId)
        .where((s) => _tipo == null || s.tipo == _tipo)
        .toList();

    // Só os tipos com dados (ou com sensores) aparecem, como no web.
    final tiposComDados = [
      for (final t in TipoSensor.values)
        if ((_series[t]?.pontos.isNotEmpty ?? false) ||
            _atuais.any((a) => a.tipo == t))
          t,
    ];
    final totalLeituras = _series.values.fold<int>(0, (s, e) => s + e.total);

    return TelaPadrao(
      modulo: ModuloAkron.graficos,
      tituloPagina: 'Monitoramento',
      aoAtualizar: _atualizar,
      children: [
        const CabecalhoPagina(
          titulo: 'Monitoramento',
          subtitulo:
              'Acompanhe os valores atuais e consulte o histórico por tipo de medição.',
          modulo: ModuloAkron.graficos,
          extra: SeloTexto('Atualização a cada 15 s', icone: Icons.sync),
          acoes: [BotaoVoltar(padrao: '/painel')],
        ),
        CartaoFiltros(
          campos: [
            CampoSelecao<int>(
              rotulo: 'Estoque',
              valor: _estoqueId ?? 0,
              itens: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Todos os autorizados'),
                ),
                for (final Estoque e in estoques)
                  DropdownMenuItem(value: e.id, child: Text(e.nome)),
              ],
              onChanged: (v) => setState(() {
                _estoqueId = (v == null || v == 0) ? null : v;
                _sensorId = null;
              }),
            ),
            CampoSelecao<int>(
              rotulo: 'Sensor',
              valor: sensores.any((s) => s.id == _sensorId) ? _sensorId : 0,
              itens: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Todos os sensores'),
                ),
                for (final s in sensores)
                  DropdownMenuItem(value: s.id, child: Text(s.nome)),
              ],
              onChanged: (v) =>
                  setState(() => _sensorId = (v == null || v == 0) ? null : v),
            ),
            CampoSelecao<TipoSensor?>(
              rotulo: 'Tipo de medição',
              valor: _tipo,
              itens: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Todos os tipos de medição'),
                ),
                for (final t in TipoSensor.values)
                  DropdownMenuItem(value: t, child: Text(t.rotuloComUnidade)),
              ],
              onChanged: (v) => setState(() {
                _tipo = v;
                _sensorId = null;
              }),
            ),
            CampoData(
              rotulo: 'Data inicial',
              valor: _dataIni,
              aoMudar: (d) => setState(() => _dataIni = d),
            ),
            CampoData(
              rotulo: 'Data final',
              valor: _dataFim,
              aoMudar: (d) => setState(() => _dataFim = d),
            ),
            CampoSelecao<int>(
              rotulo: 'Janela sem datas',
              valor: _horas,
              itens: [
                for (final e in janelasDeHoras.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _horas = v ?? 24),
            ),
          ],
          acoes: [
            ElevatedButton(
              onPressed: _aplicar,
              child: const Text('Aplicar filtros'),
            ),
            OutlinedButton(
              onPressed: _limpar,
              child: const Text('Limpar filtros'),
            ),
          ],
        ),
        if (_erro != null) FeedbackBox.erros([_erro!]),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextoAuxiliar(
            'Atualização automática ativa. Valores atuais mostram a última leitura '
            'recebida; gráficos mostram leituras e médias do período.',
          ),
        ),
        if (_carregando) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 16),
        ],
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Leituras atuais', espacoAbaixo: 6),
              const TextoAuxiliar(
                'Último valor recebido de cada sensor selecionado. O período filtra o '
                'histórico; leituras atuais preservam a data real da última medição.',
              ),
              const SizedBox(height: 14),
              if (_atuais.isEmpty && !_carregando)
                const TextoVazio('Nenhum sensor nos filtros selecionados.')
              else
                GradeResponsiva(
                  larguraMinima: 230,
                  maximoColunas: 4,
                  espaco: 12,
                  filhos: [
                    for (final a in _atuais)
                      CartaoLeituraAtual(
                        atual: a,
                        aoTocar: () =>
                            abrir(context, '/sensores/${a.sensorId}'),
                      ),
                  ],
                ),
            ],
          ),
        ),
        if (tiposComDados.isNotEmpty) ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Tipos de medição exibidos',
                style: TextStyle(fontSize: 13, color: c.textoSuave),
              ),
              for (final t in tiposComDados)
                FilterChip(
                  label: Text(t.label),
                  selected: !_ocultos.contains(t),
                  onSelected: (v) =>
                      setState(() => v ? _ocultos.remove(t) : _ocultos.add(t)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => setState(_recolhidos.clear),
                  child: const Text('Expandir todos'),
                ),
                OutlinedButton(
                  onPressed: () =>
                      setState(() => _recolhidos.addAll(TipoSensor.values)),
                  child: const Text('Recolher todos'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        for (final t in tiposComDados)
          if (!_ocultos.contains(t))
            _SecaoDoTipo(
              tipo: t,
              serie: _series[t] ?? SerieLeituras.vazia,
              recolhida: _recolhidos.contains(t),
              aoAlternar: () => setState(
                () => _recolhidos.contains(t)
                    ? _recolhidos.remove(t)
                    : _recolhidos.add(t),
              ),
            ),
        if (!_carregando)
          Padding(
            padding: const EdgeInsets.only(bottom: 18, top: 4),
            child: Text(
              '$totalLeituras leituras no período.',
              style: TextStyle(color: c.texto, fontSize: 14),
            ),
          ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Histórico completo', espacoAbaixo: 8),
              const TextoAuxiliar(
                'Consulte cada medição e exporte os registros no relatório. Cada variável '
                'tem gráfico e unidade próprios; escolha acima quais tipos exibir e recolha '
                'os que não precisa ver.',
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () {
                  final q = [
                    if (_filtro.estoqueId != null)
                      'estoque_id=${_filtro.estoqueId}',
                    if (_filtro.sensorId != null)
                      'sensor_id=${_filtro.sensorId}',
                  ].join('&');
                  abrir(context, '/relatorios${q.isEmpty ? '' : '?$q'}');
                },
                child: const Text('Consultar histórico e exportar'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Seção recolhível de um tipo de medição, com resumo e gráfico.
class _SecaoDoTipo extends StatelessWidget {
  const _SecaoDoTipo({
    required this.tipo,
    required this.serie,
    required this.recolhida,
    required this.aoAlternar,
  });

  final TipoSensor tipo;
  final SerieLeituras serie;
  final bool recolhida;
  final VoidCallback aoAlternar;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final sensores = serie.porSensor.length;
    final ultima = serie.ultima;
    final resumo = [
      '$sensores ${sensores == 1 ? 'sensor' : 'sensores'}',
      '${serie.total} leituras',
      if (ultima != null)
        'última: ${DateFormat('dd/MM/yyyy HH:mm:ss').format(ultima)}',
      if (serie.sensoresDesatualizados.isNotEmpty)
        'há sensor sem leituras recentes',
    ].join(' · ');

    return SectionCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: aoAlternar,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
              child: Row(
                children: [
                  Icon(
                    recolhida ? Icons.arrow_right : Icons.arrow_drop_down,
                    color: c.texto,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          tipo.rotuloComUnidade,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          resumo,
                          style: TextStyle(fontSize: 12.5, color: c.textoSuave),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!recolhida) ...[
            Divider(height: 1, color: c.borda),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GraficoSerie(serie: serie, unidade: tipo.unidade),
                  const SizedBox(height: 12),
                  TextoAuxiliar(legendaDoGrafico()),
                  if (serie.sensoresDesatualizados.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    FeedbackBox.aviso(
                      'Sem leituras recentes: ${_nomes(serie)}. O último valor desses '
                      'sensores está fora do prazo de comunicação.',
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _nomes(SerieLeituras s) {
    final nomes = <int, String>{
      for (final p in s.pontos)
        if (p.sensorNome != null) p.sensorId: p.sensorNome!,
      for (final a in s.atuais) a.sensorId: a.nome,
    };
    return s.sensoresDesatualizados
        .map((id) => nomes[id] ?? 'sensor $id')
        .join(', ');
  }
}

class _Filtro {
  final int? estoqueId;
  final int? sensorId;
  final TipoSensor? tipo;
  final DateTime? dataIni;
  final DateTime? dataFim;
  final int horas;

  const _Filtro({
    this.estoqueId,
    this.sensorId,
    this.tipo,
    this.dataIni,
    this.dataFim,
    this.horas = 24,
  });
}
