import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/estoque.dart';
import '../../models/filtros.dart';
import '../../models/leitura.dart';
import '../../models/sensor.dart';
import '../../navegacao/modulos.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_selecao.dart';
import '../../widgets/campos.dart';
import '../../widgets/compartilhar_arquivo.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/grade.dart';
import '../../widgets/grafico_serie.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tabela_dados.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';

final _dataHora = DateFormat('dd/MM/yyyy HH:mm:ss');

/// Relatório de qualidade ambiental — equivale a relatorio_qualidade.php:
/// filtros, exportação completa (CSV/PDF), resumo estatístico, gráficos por
/// tipo, histórico paginado e alertas do período.
class RelatorioScreen extends StatefulWidget {
  const RelatorioScreen({super.key, this.estoqueId, this.sensorId});

  final int? estoqueId;
  final int? sensorId;

  @override
  State<RelatorioScreen> createState() => _RelatorioScreenState();
}

class _RelatorioScreenState extends State<RelatorioScreen> {
  late DateTime _dataIni;
  late DateTime _dataFim;
  int? _estoqueId;
  int? _sensorId;
  TipoSensor? _tipo;
  final _minCtrl = TextEditingController();
  final _maxCtrl = TextEditingController();
  int _porPagina = 25;

  late FiltroRelatorio _filtro;
  int _pagina = 1;
  int _porPaginaAplicado = 25;

  RelatorioResultado _resultado = RelatorioResultado.vazio;
  Map<TipoSensor, SerieLeituras> _series = {};
  bool _carregando = true;
  bool _exportando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    final padrao = FiltroRelatorio.ultimaSemana();
    _dataIni = padrao.inicio;
    _dataFim = padrao.fim;
    _estoqueId = widget.estoqueId;
    _sensorId = widget.sensorId;
    _filtro = FiltroRelatorio(
      inicio: _dataIni,
      fim: _dataFim,
      estoqueId: _estoqueId,
      sensorId: _sensorId,
    );
    final app = context.read<AppState>();
    app.carregarEstoques();
    app.carregarSensores();
    _consultar(graficos: true);
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  double? _numero(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _consultar({bool graficos = false}) async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final app = context.read<AppState>();
    final r = await app.carregarRelatorio(
      _filtro,
      pagina: _pagina,
      porPagina: _porPaginaAplicado,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _carregando = false;
        _erro = r.erro;
      });
      return;
    }
    final resultado = r.dados!;
    var series = _series;
    if (graficos) {
      // Um gráfico por tipo presente no resumo (médias por intervalo).
      final tipos = [for (final s in resultado.resumo) s.tipo];
      final respostas = await Future.wait([
        for (final t in tipos)
          app.carregarLeituras(
            t,
            estoqueId: _filtro.estoqueId,
            sensorId: _filtro.sensorId,
            dataIni: _filtro.inicio,
            dataFim: _filtro.fim,
          ),
      ]);
      series = {
        for (var i = 0; i < tipos.length; i++)
          if (respostas[i].ok) tipos[i]: respostas[i].dados!,
      };
    }
    if (!mounted) return;
    setState(() {
      _resultado = resultado;
      _series = series;
      _carregando = false;
    });
  }

  void _aplicar() {
    final min = _numero(_minCtrl);
    final max = _numero(_maxCtrl);
    final erros = <String>[
      if (_dataIni.isAfter(_dataFim))
        'A data final deve ser posterior à inicial.',
      if (_minCtrl.text.trim().isNotEmpty && min == null)
        'Valor mínimo inválido.',
      if (_maxCtrl.text.trim().isNotEmpty && max == null)
        'Valor máximo inválido.',
      if (min != null && max != null && min > max)
        'O valor mínimo não pode ser maior que o máximo.',
    ];
    if (erros.isNotEmpty) {
      setState(() => _erro = erros.join('\n'));
      return;
    }
    _filtro = FiltroRelatorio(
      inicio: _dataIni,
      fim: _dataFim,
      tipo: _tipo,
      valorMin: min,
      valorMax: max,
      estoqueId: _estoqueId,
      sensorId: _sensorId,
    );
    _pagina = 1;
    _porPaginaAplicado = _porPagina;
    _consultar(graficos: true);
  }

  void _limpar() {
    final padrao = FiltroRelatorio.ultimaSemana();
    setState(() {
      _dataIni = padrao.inicio;
      _dataFim = padrao.fim;
      _estoqueId = null;
      _sensorId = null;
      _tipo = null;
      _minCtrl.clear();
      _maxCtrl.clear();
      _porPagina = 25;
    });
    _aplicar();
  }

  Future<void> _exportar(String formato) async {
    setState(() {
      _exportando = true;
      _erro = null;
    });
    final r = await context.read<AppState>().exportarRelatorio(
      formato,
      _filtro,
    );
    if (!mounted) return;
    String? erro = r.erro;
    if (r.ok) {
      erro = await compartilharArquivo(
        r.dados!,
        nome: 'akron-relatorio',
        formato: formato,
      );
    }
    if (!mounted) return;
    setState(() {
      _exportando = false;
      _erro = erro;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final r = _resultado;
    final sensores = app.sensores
        .where((s) => _estoqueId == null || s.estoqueId == _estoqueId)
        .where((s) => _tipo == null || s.tipo == _tipo)
        .toList();
    final minutosFora = NumberFormat(
      '#,##0.0',
      'pt_BR',
    ).format(r.segundosForaLimites / 60);

    return TelaPadrao(
      modulo: ModuloAkron.relatorios,
      children: [
        const CabecalhoPagina(
          titulo: 'Relatórios',
          subtitulo:
              'Analise o período e exporte todos os registros dos estoques autorizados.',
          modulo: ModuloAkron.relatorios,
          acoes: [BotaoVoltar(padrao: '/painel')],
        ),
        CartaoFiltros(
          larguraCampo: 200,
          campos: [
            CampoSelecao<int>(
              rotulo: 'Estoque',
              valor: _estoqueId ?? 0,
              itens: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Todos os autorizados'),
                ),
                for (final Estoque e in app.estoques)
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
              aoMudar: (d) => setState(() => _dataIni = d ?? _dataIni),
            ),
            CampoData(
              rotulo: 'Data final',
              valor: _dataFim,
              aoMudar: (d) => setState(() => _dataFim = d ?? _dataFim),
            ),
            TextField(
              controller: _minCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Valor mínimo',
                floatingLabelBehavior: FloatingLabelBehavior.always,
              ),
            ),
            TextField(
              controller: _maxCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Valor máximo',
                floatingLabelBehavior: FloatingLabelBehavior.always,
              ),
            ),
            CampoSelecao<int>(
              rotulo: 'Registros por página',
              valor: _porPagina,
              itens: [
                for (final n in const [25, 50, 100, 200])
                  DropdownMenuItem(value: n, child: Text('$n')),
              ],
              onChanged: (v) => setState(() => _porPagina = v ?? 25),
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
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ElevatedButton(
              onPressed: _exportando ? null : () => _exportar('csv'),
              child: const Text('Baixar CSV'),
            ),
            OutlinedButton(
              onPressed: _exportando ? null : () => _exportar('pdf'),
              child: const Text('Baixar PDF'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (_erro != null) FeedbackBox.erros(_erro!.split('\n')),
        if (_carregando) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 16),
        ],
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Resumo estatístico', espacoAbaixo: 8),
              Text(
                '${r.total} leituras · ${r.totalAlertas} alertas · $minutosFora minutos estimados fora dos limites.',
                style: TextStyle(color: c.texto, fontSize: 14),
              ),
              const SizedBox(height: 8),
              const TextoAuxiliar(
                'O tempo é estimado entre leituras consecutivas dentro do prazo de '
                'comunicação, sem preencher lacunas. Filtros por valor desativam essa '
                'estimativa. Os resumos e as exportações incluem todos os registros, '
                'independentemente da página.',
              ),
              const SizedBox(height: 14),
              if (r.resumo.isEmpty)
                const TextoVazio(
                  'Nenhuma leitura encontrada para os filtros selecionados.',
                )
              else
                TabelaDados(
                  colunas: const [
                    'Tipo',
                    'Leituras',
                    'Média',
                    'Mínimo',
                    'Máximo',
                    'Fora dos limites',
                  ],
                  linhas: [
                    for (final s in r.resumo)
                      [
                        Text(s.tipo.rotuloComUnidade),
                        Text('${s.total}'),
                        Text(formatarNumero(s.media)),
                        Text(formatarNumero(s.minimo)),
                        Text(formatarNumero(s.maximo)),
                        Text('${s.foraLimites}'),
                      ],
                  ],
                ),
            ],
          ),
        ),
        if (_series.isNotEmpty) ...[
          GradeResponsiva(
            larguraMinima: 420,
            maximoColunas: 2,
            filhos: [
              for (final e in _series.entries)
                SectionCard(
                  margin: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TituloCartao('${e.key.label} no período'),
                      GraficoSerie(
                        serie: e.value,
                        unidade: e.key.unidade,
                        altura: 240,
                      ),
                      const SizedBox(height: 10),
                      TextoAuxiliar(legendaDoGrafico(historico: true)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Histórico de leituras'),
              if (r.leituras.isEmpty)
                const TextoVazio('Nenhuma leitura no período.')
              else
                TabelaDados(
                  colunas: const [
                    'Data e horário',
                    'Estoque',
                    'Sensor',
                    'Tipo',
                    'Valor',
                    'Unidade',
                    'Situação',
                    'Origem',
                  ],
                  linhas: [
                    for (final l in r.leituras)
                      [
                        Text(_dataHora.format(l.lidoEm)),
                        Text(l.estoqueNome ?? ''),
                        Text(l.sensorNome ?? ''),
                        Text(l.sensorTipo.label),
                        Text(formatarNumero(l.valor)),
                        Text(l.sensorTipo.unidade),
                        StatusBadge.situacao(l.situacao),
                        Text(rotuloOrigem(l.origem)),
                      ],
                  ],
                ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_pagina > 1)
                    OutlinedButton(
                      onPressed: () {
                        _pagina--;
                        _consultar();
                      },
                      child: const Text('Anterior'),
                    ),
                  Text(
                    'Página $_pagina de ${r.totalPaginas} · até $_porPaginaAplicado leituras por página',
                    style: TextStyle(color: c.textoSuave, fontSize: 13),
                  ),
                  if (r.temMaisPaginas)
                    OutlinedButton(
                      onPressed: () {
                        _pagina++;
                        _consultar();
                      },
                      child: const Text('Próxima'),
                    ),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Alertas no período', espacoAbaixo: 6),
              const TextoAuxiliar(
                'Até 25 ocorrências recentes. O PDF inclui todos os alertas filtrados.',
              ),
              const SizedBox(height: 12),
              if (r.alertas.isEmpty)
                const TextoVazio('Nenhum alerta no período.')
              else
                TabelaDados(
                  colunas: const [
                    'Data',
                    'Estoque / sensor',
                    'Mensagem',
                    'Gravidade / status',
                  ],
                  linhas: [
                    for (final a in r.alertas)
                      [
                        Text(_dataHora.format(a.criadoEm)),
                        Text('${a.estoqueNome ?? ''} / ${a.sensorNome ?? ''}'),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: Text(a.mensagem),
                        ),
                        Text('${a.severidade.label} / ${a.status.label}'),
                      ],
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
