import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/alerta.dart';
import '../../models/estoque.dart';
import '../../models/filtros.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_selecao.dart';
import '../../widgets/campos.dart';
import '../../widgets/cartao_alerta.dart';
import '../../widgets/compartilhar_arquivo.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/section_card.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';

/// Alertas — equivale a app/views/graficos/alerta.php: filtros combinados,
/// contagem de alertas ativos por gravidade, exportação completa em CSV/PDF e
/// o histórico em cartões, com reconhecimento e resolução (administrador).
class AlertasScreen extends StatefulWidget {
  const AlertasScreen({super.key, this.estoqueId, this.sensorId});

  final int? estoqueId;
  final int? sensorId;

  @override
  State<AlertasScreen> createState() => _AlertasScreenState();
}

class _AlertasScreenState extends State<AlertasScreen> {
  // Filtros em edição.
  int? _estoqueId;
  int? _sensorId;
  Severidade? _severidade;
  StatusAlerta? _status;
  DateTime? _dataInicial;
  DateTime? _dataFinal;
  int _porPagina = 10;

  // Consulta em vigor.
  FiltroAlertas _filtro = const FiltroAlertas();
  int _pagina = 1;
  int _porPaginaAplicado = 10;

  PaginaAlertas _dados = PaginaAlertas.vazia;
  bool _carregando = true;
  bool _exportando = false;
  String? _mensagem;
  List<String> _erros = [];

  @override
  void initState() {
    super.initState();
    _estoqueId = widget.estoqueId;
    _sensorId = widget.sensorId;
    _filtro = FiltroAlertas(estoqueId: _estoqueId, sensorId: _sensorId);
    final app = context.read<AppState>();
    _mensagem = app.consumirMensagem();
    app.carregarEstoques();
    app.carregarSensores();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final r = await context.read<AppState>().consultarAlertas(
      filtro: _filtro,
      pagina: _pagina,
      porPagina: _porPaginaAplicado,
    );
    if (!mounted) return;
    setState(() {
      _carregando = false;
      if (r.ok) {
        _dados = r.dados!;
        _erros = [];
      } else {
        _erros = [r.erro!];
      }
    });
  }

  void _filtrar() {
    if (_dataInicial != null &&
        _dataFinal != null &&
        _dataInicial!.isAfter(_dataFinal!)) {
      setState(() => _erros = ['A data final deve ser posterior à inicial.']);
      return;
    }
    _filtro = FiltroAlertas(
      estoqueId: _estoqueId,
      sensorId: _sensorId,
      severidade: _severidade,
      status: _status,
      dataInicial: _dataInicial,
      dataFinal: _dataFinal,
    );
    _pagina = 1;
    _porPaginaAplicado = _porPagina;
    _mensagem = null;
    _carregar();
  }

  void _limpar() {
    setState(() {
      _estoqueId = null;
      _sensorId = null;
      _severidade = null;
      _status = null;
      _dataInicial = null;
      _dataFinal = null;
      _porPagina = 10;
    });
    _filtrar();
  }

  void _irPara(int pagina) {
    _pagina = pagina;
    _carregar();
  }

  Future<void> _acao(Future<ResultadoOperacao> Function() acao) async {
    final r = await acao();
    if (!mounted) return;
    setState(() {
      _mensagem = r.temErro ? null : r.mensagem;
      _erros = r.erros;
    });
    await _carregar();
  }

  Future<void> _exportar(String formato) async {
    setState(() {
      _exportando = true;
      _erros = [];
    });
    final r = await context.read<AppState>().exportarAlertas(formato, _filtro);
    if (!mounted) return;
    String? erro = r.erro;
    if (r.ok) {
      erro = await compartilharArquivo(
        r.dados!,
        nome: 'akron-alertas',
        formato: formato,
      );
    }
    if (!mounted) return;
    setState(() {
      _exportando = false;
      if (erro != null) _erros = [erro];
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final sensores = app.sensores
        .where((s) => _estoqueId == null || s.estoqueId == _estoqueId)
        .toList();
    final total = _dados.total;
    final totalPaginas = _dados.totalPaginas;
    final de = total == 0 ? 0 : (_pagina - 1) * _porPaginaAplicado + 1;
    final ate = (_pagina * _porPaginaAplicado).clamp(0, total);
    final criticos = _dados.contagem[Severidade.critico] ?? 0;

    return TelaPadrao(
      modulo: ModuloAkron.alertas,
      aoAtualizar: _carregar,
      children: [
        CabecalhoPagina(
          titulo: 'Alertas',
          subtitulo:
              'Acompanhe irregularidades, reconheça ocorrências e registre o atendimento. '
              'Alertas resolvidos são excluídos automaticamente $diasParaExclusaoDeAlertas dias após a resolução.',
          modulo: ModuloAkron.alertas,
          acoes: [
            const BotaoVoltar(padrao: '/painel'),
            if (app.ehAdmin)
              ElevatedButton(
                onPressed: () async {
                  final msg = await abrir(context, '/alertas/novo');
                  if (msg != null && mounted) {
                    setState(() => _mensagem = msg);
                    _carregar();
                  }
                },
                child: const Text('Adicionar alerta'),
              ),
          ],
        ),
        FeedbackBox.sucesso(_mensagem),
        FeedbackBox.erros(_erros),
        CartaoFiltros(
          campos: [
            CampoSelecao<int>(
              rotulo: 'Estoque',
              valor: _estoqueId ?? 0,
              itens: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Todos autorizados'),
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
                  child: Text('Todas as opções'),
                ),
                for (final s in sensores)
                  DropdownMenuItem(value: s.id, child: Text(s.nome)),
              ],
              onChanged: (v) =>
                  setState(() => _sensorId = (v == null || v == 0) ? null : v),
            ),
            CampoSelecao<Severidade?>(
              rotulo: 'Gravidade',
              valor: _severidade,
              itens: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Todas as opções'),
                ),
                for (final s in Severidade.values)
                  DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (v) => setState(() => _severidade = v),
            ),
            CampoSelecao<StatusAlerta?>(
              rotulo: 'Status',
              valor: _status,
              itens: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Todas as opções'),
                ),
                for (final s in StatusAlerta.values)
                  DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (v) => setState(() => _status = v),
            ),
            CampoData(
              rotulo: 'Data inicial',
              valor: _dataInicial,
              aoMudar: (d) => setState(() => _dataInicial = d),
            ),
            CampoData(
              rotulo: 'Data final',
              valor: _dataFinal,
              aoMudar: (d) => setState(() => _dataFinal = d),
            ),
            CampoSelecao<int>(
              rotulo: 'Registros por página',
              valor: _porPagina,
              itens: [
                for (final n in const [10, 25, 50, 100])
                  DropdownMenuItem(value: n, child: Text('$n')),
              ],
              onChanged: (v) => setState(() => _porPagina = v ?? 10),
            ),
          ],
          acoes: [
            ElevatedButton(onPressed: _filtrar, child: const Text('Filtrar')),
            OutlinedButton(onPressed: _limpar, child: const Text('Limpar')),
          ],
        ),
        if (criticos > 0)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.erroFundo,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.erroBorda),
            ),
            child: Text.rich(
              TextSpan(
                style: TextStyle(color: c.erro, fontSize: 13.5),
                children: [
                  TextSpan(
                    text: '$criticos alerta(s) crítico(s) ativo(s)',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const TextSpan(
                    text:
                        ' nos filtros selecionados. Os críticos pendentes aparecem primeiro na lista.',
                  ),
                ],
              ),
            ),
          ),
        _ContagemPorGravidade(contagem: _dados.contagem),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton(
              onPressed: _exportando ? null : () => _exportar('csv'),
              child: const Text('Baixar alertas em CSV'),
            ),
            OutlinedButton(
              onPressed: _exportando ? null : () => _exportar('pdf'),
              child: const Text('Baixar alertas em PDF'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Histórico de alertas', espacoAbaixo: 6),
              Text(
                '$total registro(s). Reconhecimento, normalização e resolução são momentos diferentes do atendimento.',
                style: TextStyle(color: c.texto, fontSize: 14),
              ),
              const SizedBox(height: 16),
              if (_carregando)
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (_dados.alertas.isEmpty && !_carregando)
                const TextoVazio(
                  'Nenhum alerta encontrado para os filtros selecionados.',
                ),
              for (final a in _dados.alertas)
                CartaoAlerta(
                  key: ValueKey('alerta-${a.id}-${a.status.chave}'),
                  alerta: a,
                  aoReconhecer: app.ehAdmin
                      ? () => _acao(
                          () => context.read<AppState>().reconhecerAlerta(a.id),
                        )
                      : null,
                  aoResolver: app.ehAdmin
                      ? (obs) => _acao(
                          () => context.read<AppState>().resolverAlerta(
                            a.id,
                            observacoes: obs,
                          ),
                        )
                      : null,
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_pagina > 1) ...[
                    OutlinedButton(
                      onPressed: () => _irPara(1),
                      child: const Text('«', semanticsLabel: 'Primeira página'),
                    ),
                    OutlinedButton(
                      onPressed: () => _irPara(_pagina - 1),
                      child: const Text('Anterior'),
                    ),
                  ],
                  Text(
                    'Mostrando $de–$ate de $total · página $_pagina de $totalPaginas',
                    style: TextStyle(color: c.textoSuave, fontSize: 13),
                  ),
                  if (_pagina < totalPaginas) ...[
                    OutlinedButton(
                      onPressed: () => _irPara(_pagina + 1),
                      child: const Text('Próxima'),
                    ),
                    OutlinedButton(
                      onPressed: () => _irPara(totalPaginas),
                      child: const Text('»', semanticsLabel: 'Última página'),
                    ),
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

/// Os três quadros "N Crítico · ativos", "Atenção · ativos", "Informativo · ativos".
class _ContagemPorGravidade extends StatelessWidget {
  const _ContagemPorGravidade({required this.contagem});

  final Map<Severidade, int> contagem;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    Widget quadro(Severidade s) {
      final (cor, fundo) = switch (s) {
        Severidade.critico => (c.erro, c.erroFundo),
        Severidade.atencao => (c.alerta, c.alertaFundo),
        Severidade.info => (c.primaria, c.infoFundo),
      };
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: fundo,
          borderRadius: BorderRadius.circular(10),
          border: Border(top: BorderSide(color: cor, width: 3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${contagem[s] ?? 0}',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.w700,
                fontSize: 22,
                color: c.texto,
                height: 1,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '${s.label} · ativos',
                style: TextStyle(color: c.texto, fontSize: 14),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, r) {
        if (r.maxWidth < 520) {
          return Column(
            children: [
              for (final s in Severidade.values) ...[
                quadro(s),
                const SizedBox(height: 10),
              ],
            ],
          );
        }
        return Row(
          children: [
            for (final (i, s) in Severidade.values.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: quadro(s)),
            ],
          ],
        );
      },
    );
  }
}
