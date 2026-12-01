import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/alerta.dart';
import '../models/filtros.dart';
import '../models/leitura.dart';
import '../models/sensor.dart';
import '../navegacao/navegacao.dart';
import '../state/app_state.dart';
import 'campo_selecao.dart';
import 'campos.dart';
import 'cartao_alerta.dart';
import 'compartilhar_arquivo.dart';
import 'feedback_box.dart';
import 'grade.dart';
import 'grafico_serie.dart';
import 'section_card.dart';
import 'status_badge.dart';
import 'tabela_dados.dart';
import 'titulos.dart';

/// Início de "todo o histórico" (antes de qualquer instalação do sistema).
final DateTime inicioDoHistorico = DateTime(2020, 1, 1);

/// Histórico de um estoque ou de um sensor (partials/historico_entidade.php):
/// período, exportação, gráficos por tipo, alertas recentes (5 + 10 por
/// toque) e leituras em grupos de 25.
class HistoricoEntidade extends StatefulWidget {
  const HistoricoEntidade({
    super.key,
    this.estoqueId,
    this.sensorId,
    this.tipo,
    this.sensores = const [],
    required this.nomeArquivo,
  });

  final int? estoqueId;
  final int? sensorId;

  /// Tipo do sensor (detalhes de sensor): só esse gráfico é exibido.
  final TipoSensor? tipo;

  /// Sensores do estoque, para o filtro "Sensor" (detalhes de estoque).
  final List<Sensor> sensores;

  /// Nome base do arquivo exportado (ex.: `estoque-3`).
  final String nomeArquivo;

  @override
  State<HistoricoEntidade> createState() => _HistoricoEntidadeState();
}

class _HistoricoEntidadeState extends State<HistoricoEntidade> {
  DateTime? _dataIni;
  DateTime? _dataFim;
  int? _sensorId;

  late FiltroRelatorio _filtro;
  final List<Leitura> _leituras = [];
  int _totalLeituras = 0;
  int _paginaLeituras = 1;
  final List<Alerta> _alertas = [];
  int _totalAlertas = 0;
  int _alertasVisiveis = 5;
  Map<TipoSensor, SerieLeituras> _series = {};
  bool _carregando = true;
  bool _exportando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _sensorId = widget.sensorId;
    _filtro = _montarFiltro();
    _carregar();
  }

  FiltroRelatorio _montarFiltro() {
    final hoje = DateTime.now();
    return FiltroRelatorio(
      inicio: _dataIni ?? inicioDoHistorico,
      fim: _dataFim ?? DateTime(hoje.year, hoje.month, hoje.day),
      estoqueId: widget.estoqueId,
      sensorId: _sensorId,
    );
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final app = context.read<AppState>();
    final f = _filtro;
    final relatorio = app.carregarRelatorio(f, pagina: 1, porPagina: 25);
    final alertas = app.consultarAlertas(
      filtro: FiltroAlertas(
        estoqueId: f.estoqueId,
        sensorId: f.sensorId,
        dataInicial: _dataIni,
        dataFinal: _dataFim,
      ),
      porPagina: 100,
    );
    final tipos = widget.tipo != null ? [widget.tipo!] : TipoSensor.values;
    final series = Future.wait([
      for (final t in tipos)
        app.carregarLeituras(
          t,
          estoqueId: f.estoqueId,
          sensorId: f.sensorId,
          dataIni: _dataIni ?? inicioDoHistorico,
          dataFim: f.fim,
        ),
    ]);

    final r = await relatorio;
    final a = await alertas;
    final s = await series;
    if (!mounted) return;
    setState(() {
      _carregando = false;
      _erro = r.erro ?? a.erro;
      _leituras
        ..clear()
        ..addAll(r.dados?.leituras ?? const []);
      _totalLeituras = r.dados?.total ?? 0;
      _paginaLeituras = 1;
      // Os mais recentes primeiro (o servidor prioriza os ativos).
      final lista = [...?a.dados?.alertas]
        ..sort((x, y) => y.criadoEm.compareTo(x.criadoEm));
      _alertas
        ..clear()
        ..addAll(lista);
      _totalAlertas = a.dados?.total ?? 0;
      _alertasVisiveis = 5;
      _series = {
        for (var i = 0; i < tipos.length; i++)
          if (s[i].ok && s[i].dados!.pontos.isNotEmpty) tipos[i]: s[i].dados!,
      };
    });
  }

  Future<void> _maisLeituras() async {
    final r = await context.read<AppState>().carregarRelatorio(
      _filtro,
      pagina: _paginaLeituras + 1,
      porPagina: 25,
    );
    if (!mounted || !r.ok) return;
    setState(() {
      _paginaLeituras++;
      _leituras.addAll(r.dados!.leituras);
    });
  }

  void _aplicar({bool todo = false}) {
    if (todo) {
      _dataIni = null;
      _dataFim = null;
    }
    if (_dataIni != null && _dataFim != null && _dataIni!.isAfter(_dataFim!)) {
      setState(() => _erro = 'A data final deve ser posterior à inicial.');
      return;
    }
    _filtro = _montarFiltro();
    _carregar();
  }

  Future<void> _exportar(String formato) async {
    setState(() => _exportando = true);
    final r = await context.read<AppState>().exportarRelatorio(
      formato,
      _filtro,
    );
    String? erro = r.erro;
    if (r.ok) {
      erro = await compartilharArquivo(
        r.dados!,
        nome: 'akron-${widget.nomeArquivo}',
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
    final data = DateFormat('dd/MM/yyyy HH:mm:ss');
    final visiveis = _alertas.take(_alertasVisiveis).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Histórico ambiental'),
              CartaoFiltrosSimples(
                campos: [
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
                  if (widget.sensores.isNotEmpty)
                    CampoSelecao<int>(
                      rotulo: 'Sensor',
                      valor: _sensorId ?? 0,
                      itens: [
                        const DropdownMenuItem(
                          value: 0,
                          child: Text('Todos os sensores do estoque'),
                        ),
                        for (final s in widget.sensores)
                          DropdownMenuItem(value: s.id, child: Text(s.nome)),
                      ],
                      onChanged: (v) => setState(
                        () => _sensorId = (v == null || v == 0) ? null : v,
                      ),
                    ),
                ],
                acoes: [
                  ElevatedButton(
                    onPressed: _aplicar,
                    child: const Text('Aplicar período'),
                  ),
                  OutlinedButton(
                    onPressed: () => _aplicar(todo: true),
                    child: const Text('Todo o histórico'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton(
              onPressed: _exportando ? null : () => _exportar('csv'),
              child: const Text('Baixar informações em CSV'),
            ),
            OutlinedButton(
              onPressed: _exportando ? null : () => _exportar('pdf'),
              child: const Text('Baixar informações em PDF'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const TextoAuxiliar(
          'Inclui o resumo, todas as leituras e todos os alertas do período escolhido.',
        ),
        const SizedBox(height: 16),
        if (_erro != null) FeedbackBox.erros([_erro!]),
        if (_carregando) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 16),
        ],
        if (_series.isNotEmpty) ...[
          GradeResponsiva(
            larguraMinima: 420,
            maximoColunas: widget.tipo != null ? 1 : 2,
            filhos: [
              for (final e in _series.entries)
                SectionCard(
                  margin: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TituloCartao(e.key.rotuloComUnidade),
                      GraficoSerie(
                        serie: e.value,
                        unidade: e.key.unidade,
                        altura: 240,
                      ),
                      const SizedBox(height: 10),
                      const TextoAuxiliar(
                        'Histórico: médias por intervalo e limites vigentes em cada leitura.',
                      ),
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
              const TituloCartao('Alertas recentes', espacoAbaixo: 6),
              TextoAuxiliar(
                '$_totalAlertas ocorrência(s) no período. As cinco mais recentes aparecem primeiro.',
              ),
              const SizedBox(height: 14),
              if (visiveis.isEmpty && !_carregando)
                const TextoVazio('Nenhum alerta no período.'),
              for (final a in visiveis) CartaoAlerta(alerta: a),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (_alertasVisiveis < _alertas.length)
                    OutlinedButton(
                      onPressed: () => setState(() => _alertasVisiveis += 10),
                      child: const Text('Mostrar mais alertas'),
                    ),
                  OutlinedButton(
                    onPressed: () => abrir(
                      context,
                      widget.sensorId != null
                          ? '/alertas?sensor_id=${widget.sensorId}'
                          : '/alertas?estoque_id=${widget.estoqueId}',
                    ),
                    child: const Text('Consultar todos os alertas'),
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
              const TituloCartao('Leituras registradas', espacoAbaixo: 6),
              TextoAuxiliar(
                '$_totalLeituras leituras no período. Carregamento de 25 registros por vez.',
              ),
              const SizedBox(height: 14),
              if (_leituras.isEmpty && !_carregando)
                const TextoVazio('Nenhuma leitura no período.')
              else
                TabelaDados(
                  colunas: const [
                    'Data e horário',
                    'Sensor',
                    'Estoque',
                    'Valor',
                    'Estado ambiental',
                    'Origem',
                  ],
                  linhas: [
                    for (final l in _leituras)
                      [
                        Text(data.format(l.lidoEm)),
                        Text(l.sensorNome ?? ''),
                        Text(l.estoqueNome ?? ''),
                        Text(formatarComUnidade(l.valor, l.sensorTipo.unidade)),
                        StatusBadge.situacao(l.situacao),
                        Text(rotuloOrigem(l.origem)),
                      ],
                  ],
                ),
              if (_leituras.length < _totalLeituras) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _maisLeituras,
                  child: const Text('Mostrar mais'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Campos de filtro lado a lado (sem cartão próprio) e os botões.
class CartaoFiltrosSimples extends StatelessWidget {
  const CartaoFiltrosSimples({
    super.key,
    required this.campos,
    required this.acoes,
  });

  final List<Widget> campos;
  final List<Widget> acoes;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, r) {
        final largura = r.maxWidth;
        final w = largura < 560 ? largura : 220.0;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            for (final campo in campos) SizedBox(width: w, child: campo),
            ...acoes,
          ],
        );
      },
    );
  }
}
