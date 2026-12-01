import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/alerta.dart';
import '../../models/estoque.dart';
import '../../models/painel.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_selecao.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tela_padrao.dart';

/// Painel inicial — central de navegação do ÁKRON (app/views/dashboard/painel.php,
/// revisão 4.0): saudação, filtro de estoque, indicadores por importância,
/// última leitura e os módulos em três grupos, com os alertas recentes.
/// Atualiza sozinho a cada 15 s, como o painel web.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  ResumoPainel? _resumo;
  String? _erro;
  String? _mensagem;
  bool _carregando = true;
  int? _estoqueId;
  Timer? _timer;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _mensagem = app.consumirMensagem();
    app.carregarEstoques();
    _carregar();
    _timer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _carregar(silencioso: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _carregar({bool silencioso = false}) async {
    if (_ocupado) return;
    _ocupado = true;
    if (!silencioso) setState(() => _carregando = true);
    final resposta = await context.read<AppState>().carregarResumo(
      estoqueId: _estoqueId,
    );
    _ocupado = false;
    if (!mounted) return;
    setState(() {
      _resumo = resposta.dados ?? _resumo;
      _erro = resposta.erro;
      _carregando = false;
    });
  }

  String get _saudacao {
    final hora = DateTime.now().hour;
    return hora < 5
        ? 'Boa madrugada'
        : (hora < 12 ? 'Bom dia' : (hora < 18 ? 'Boa tarde' : 'Boa noite'));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final textos = Theme.of(context).textTheme;
    final primeiroNome = (app.usuarioLogado?.nome ?? '')
        .trim()
        .split(' ')
        .first;
    final largo = MediaQuery.sizeOf(context).width >= 760;
    final resumo = _resumo;

    final filtroEstoque = SizedBox(
      width: largo ? 260 : double.infinity,
      child: CampoSelecao<int>(
        rotulo: 'Estoque',
        valor: _estoqueId ?? 0,
        itens: [
          const DropdownMenuItem(value: 0, child: Text('Todos os autorizados')),
          for (final Estoque e in app.estoques)
            DropdownMenuItem(value: e.id, child: Text(e.nome)),
        ],
        onChanged: (v) {
          setState(() => _estoqueId = (v == null || v == 0) ? null : v);
          _carregar();
        },
      ),
    );

    final abertura = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$_saudacao${primeiroNome.isEmpty ? '' : ', $primeiroNome'}'
              .toUpperCase(),
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
            letterSpacing: 0.8,
            color: c.textoSuave,
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text('Painel do ÁKRON', style: textos.headlineMedium),
        ),
        const SizedBox(height: 6),
        Text(
          'Condições ambientais, comunicação e alertas que precisam de atenção.',
          style: textos.bodyLarge?.copyWith(color: c.textoSuave),
        ),
      ],
    );

    return TelaPadrao(
      aoAtualizar: _carregar,
      children: [
        if (largo)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: abertura),
              const SizedBox(width: 20),
              filtroEstoque,
            ],
          )
        else ...[
          abertura,
          const SizedBox(height: 16),
          filtroEstoque,
        ],
        const SizedBox(height: 18),
        FeedbackBox.sucesso(_mensagem),
        if (_carregando && resumo == null) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 16),
        ],
        if (_erro != null)
          FeedbackBox.aviso(
            '$_erro${resumo == null ? '' : ' Os dados exibidos podem estar desatualizados.'}',
          ),
        _Indicadores(resumo: resumo),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.schedule, size: 16, color: c.textoSuave),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(color: c.textoSuave, fontSize: 13.5),
                  children: [
                    const TextSpan(text: 'Última leitura recebida: '),
                    TextSpan(
                      text: resumo?.ultimaLeitura == null
                          ? 'Nenhuma leitura recebida'
                          : DateFormat(
                              'dd/MM/yyyy HH:mm:ss',
                            ).format(resumo!.ultimaLeitura!),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: c.texto,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 30),
        for (final grupo in GrupoModulo.values)
          _GrupoDeModulos(
            grupo: grupo,
            ehAdmin: app.ehAdmin,
            alertasRecentes: grupo == GrupoModulo.monitoramento
                ? _AlertasRecentes(alertas: resumo?.alertasRecentes ?? const [])
                : null,
            aoVoltar: _carregar,
          ),
      ],
    );
  }
}

/// Indicadores por importância (os dois primeiros ganham destaque). Os que
/// indicam problema ficam em tom de atenção quando o valor passa de zero.
class _Indicadores extends StatelessWidget {
  const _Indicadores({required this.resumo});

  final ResumoPainel? resumo;

  @override
  Widget build(BuildContext context) {
    final r = resumo;
    final itens = [
      _Indicador(
        valor: r?.alertasPendentes,
        rotulo: 'Alertas ativos',
        ajuda: 'Pendentes ou reconhecidos, ainda sem resolução',
        icone: Icons.warning_amber_rounded,
        problema: true,
        destaque: true,
      ),
      _Indicador(
        valor: r?.estoquesIrregulares,
        rotulo: 'Estoques com irregularidade',
        ajuda: 'Condição ambiental em atenção ou crítica',
        icone: Icons.gpp_maybe_outlined,
        problema: true,
        destaque: true,
      ),
      _Indicador(
        valor: r?.estoquesComunicacao,
        rotulo: 'Falhas de comunicação',
        ajuda: 'Estoques com sensores sem comunicação',
        icone: Icons.wifi_off_rounded,
        problema: true,
      ),
      _Indicador(
        valor: r?.sensoresOnline,
        rotulo: 'Sensores online',
        ajuda: 'Enviando leituras dentro do prazo',
        icone: Icons.sensors_rounded,
      ),
      _Indicador(
        valor: r?.estoquesTotal,
        rotulo: 'Estoques cadastrados',
        ajuda: 'Dentro do seu escopo de acesso',
        icone: Icons.warehouse_outlined,
      ),
    ];

    return LayoutBuilder(
      builder: (context, restricoes) {
        const espaco = 14.0;
        final w = restricoes.maxWidth;
        if (w < 560) {
          return Column(
            children: [
              for (final i in itens) ...[i, const SizedBox(height: espaco)],
            ],
          );
        }
        final destaque = (w - espaco) / 2;
        final demais = w >= 860 ? (w - espaco * 2) / 3 : (w - espaco) / 2;
        return Wrap(
          spacing: espaco,
          runSpacing: espaco,
          children: [
            for (final i in itens)
              SizedBox(width: i.destaque ? destaque : demais, child: i),
          ],
        );
      },
    );
  }
}

class _Indicador extends StatelessWidget {
  const _Indicador({
    required this.valor,
    required this.rotulo,
    required this.ajuda,
    required this.icone,
    this.problema = false,
    this.destaque = false,
  });

  final int? valor;
  final String rotulo;
  final String ajuda;
  final IconData icone;
  final bool problema;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final emAtencao = problema && (valor ?? 0) > 0;
    final corDestaque = emAtencao ? c.alerta : c.textoSuave;
    final corValor = emAtencao ? c.alerta : c.texto;

    return Semantics(
      label: '$rotulo: ${valor ?? 'carregando'}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: EdgeInsets.symmetric(
          horizontal: 20,
          vertical: destaque ? 22 : 18,
        ),
        decoration: BoxDecoration(
          color: c.fundoCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: emAtencao ? c.alertaBorda : c.borda,
            width: emAtencao ? 1.4 : 1,
          ),
          boxShadow: c.sombra,
        ),
        child: Row(
          children: [
            Container(
              width: destaque ? 52 : 44,
              height: destaque ? 52 : 44,
              decoration: BoxDecoration(
                color: emAtencao ? c.alertaFundo : c.fundoCardAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: emAtencao ? c.alertaBorda : c.borda),
              ),
              child: Icon(icone, color: corDestaque, size: destaque ? 24 : 21),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    valor == null ? '—' : '$valor',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontWeight: FontWeight.w700,
                      fontSize: destaque ? 34 : 28,
                      height: 1.1,
                      color: corValor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    rotulo,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: c.texto,
                    ),
                  ),
                  Text(
                    ajuda,
                    style: TextStyle(fontSize: 12.5, color: c.textoSuave),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Um grupo de módulos (Monitoramento, Gestão, Pessoal) com seus cartões.
class _GrupoDeModulos extends StatelessWidget {
  const _GrupoDeModulos({
    required this.grupo,
    required this.ehAdmin,
    required this.aoVoltar,
    this.alertasRecentes,
  });

  final GrupoModulo grupo;
  final bool ehAdmin;
  final Widget? alertasRecentes;
  final Future<void> Function() aoVoltar;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final modulos = ModuloAkron.visiveis(
      ehAdmin: ehAdmin,
    ).where((m) => m.grupo == grupo).toList();
    if (modulos.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 14,
            runSpacing: 4,
            children: [
              Semantics(
                header: true,
                child: Text(
                  grupo.titulo.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    letterSpacing: 2.4,
                    color: c.link,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: Text(
                  grupo.descricao,
                  style: TextStyle(fontSize: 13, color: c.textoSuave),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, restricoes) {
              const espaco = 14.0;
              final w = restricoes.maxWidth;
              final colunas = w < 600
                  ? 1
                  : (modulos.length == 3 && w >= 860
                        ? 3
                        : (modulos.length == 1 ? 1 : 2));
              final largura = (w - espaco * (colunas - 1)) / colunas;
              return Wrap(
                spacing: espaco,
                runSpacing: espaco,
                children: [
                  for (final m in modulos)
                    SizedBox(
                      width: largura,
                      child: _CartaoModulo(
                        modulo: m,
                        descricao: m.descricaoPara(ehAdmin: ehAdmin),
                        aoVoltar: aoVoltar,
                      ),
                    ),
                ],
              );
            },
          ),
          if (alertasRecentes != null) ...[
            const SizedBox(height: 14),
            alertasRecentes!,
          ],
        ],
      ),
    );
  }
}

/// Cartão de navegação de um módulo: ícone com a cor do módulo, nome,
/// descrição e seta. A borda ganha a cor do módulo ao passar o mouse.
class _CartaoModulo extends StatefulWidget {
  const _CartaoModulo({
    required this.modulo,
    required this.descricao,
    required this.aoVoltar,
    this.titulo,
    this.filho,
  });

  final ModuloAkron modulo;
  final String descricao;
  final String? titulo;
  final Widget? filho;
  final Future<void> Function() aoVoltar;

  @override
  State<_CartaoModulo> createState() => _CartaoModuloState();
}

class _CartaoModuloState extends State<_CartaoModulo> {
  bool _sobre = false;

  Future<void> _abrir() async {
    await abrir(context, widget.modulo.rota);
    if (mounted) widget.aoVoltar();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final m = widget.modulo;
    final acento = m.acento(context);

    return MouseRegion(
      onEnter: (_) => setState(() => _sobre = true),
      onExit: (_) => setState(() => _sobre = false),
      child: Semantics(
        button: true,
        label: '${widget.titulo ?? m.titulo}. ${widget.descricao}',
        excludeSemantics: true,
        child: Material(
          color: c.fundoCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: _sobre ? acento.withValues(alpha: 0.6) : c.borda,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _abrir,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconeModulo(icone: m.icone, cor: acento, tamanho: 46),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.titulo ?? m.titulo,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.w600,
                                fontSize: 15.5,
                                color: c.texto,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.descricao,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                color: c.textoSuave,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      AnimatedSlide(
                        duration: const Duration(milliseconds: 150),
                        offset: Offset(_sobre ? 0.2 : 0, 0),
                        child: Icon(
                          Icons.arrow_forward,
                          size: 19,
                          color: _sobre ? acento : c.textoSuave,
                        ),
                      ),
                    ],
                  ),
                  ?widget.filho,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Alertas recentes": últimas irregularidades; toque para ver todos.
class _AlertasRecentes extends StatelessWidget {
  const _AlertasRecentes({required this.alertas});

  final List<AlertaResumo> alertas;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final data = DateFormat('dd/MM/yyyy HH:mm:ss');
    return _CartaoModulo(
      modulo: ModuloAkron.alertas,
      titulo: 'Alertas recentes',
      descricao:
          'Últimas irregularidades detectadas. Toque para consultar todos os alertas.',
      aoVoltar: () async {},
      filho: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: alertas.isEmpty
            ? Text(
                'Nenhum alerta ativo. Os alertas aparecem aqui quando alguma medição ultrapassar os limites.',
                style: TextStyle(
                  color: c.textoSuave,
                  fontStyle: FontStyle.italic,
                  fontSize: 13,
                ),
              )
            : Column(
                children: [
                  for (final a in alertas)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.fundoCardAlt.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border(
                          left: BorderSide(
                            width: 3,
                            color: switch (a.severidade) {
                              'critico' => c.erro,
                              'atencao' => c.alerta,
                              _ => c.primaria,
                            },
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusBadge.severidade(
                                Severidade.porChave(a.severidade),
                              ),
                              Text(
                                a.mensagem,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: c.texto,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              a.estoqueNome,
                              a.sensorNome,
                              if (a.criadoEm != null) data.format(a.criadoEm!),
                              StatusAlerta.porChave(a.status).label,
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.textoSuave,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
