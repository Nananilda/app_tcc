import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/estoque.dart';
import '../../models/painel.dart';
import '../../models/sensor.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/cartao_leitura_atual.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/grade.dart';
import '../../widgets/historico_entidade.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';
import 'estoques_screen.dart';

/// Detalhes do estoque — equivale a estoques/detalhes.php: estado geral em
/// destaque, atalhos, leituras atuais dos sensores e histórico.
class EstoqueDetalhesScreen extends StatefulWidget {
  const EstoqueDetalhesScreen({super.key, required this.id});

  final int id;

  @override
  State<EstoqueDetalhesScreen> createState() => _EstoqueDetalhesScreenState();
}

class _EstoqueDetalhesScreenState extends State<EstoqueDetalhesScreen> {
  Estoque? _estoque;
  List<ValorAtual> _atuais = [];
  List<Sensor> _sensores = [];
  String? _erro;
  String? _mensagem;
  bool _carregando = true;
  int _versao = 0;

  @override
  void initState() {
    super.initState();
    _mensagem = context.read<AppState>().consumirMensagem();
    _carregar();
  }

  Future<void> _carregar() async {
    final app = context.read<AppState>();
    // Os números do resumo (condição, comunicação, alertas) vêm da listagem.
    await app.carregarEstoques();
    final resumo = await app.carregarResumo(estoqueId: widget.id);
    await app.carregarSensores(estoqueId: widget.id);
    if (!mounted) return;
    final estoque = app.estoques.where((e) => e.id == widget.id).firstOrNull;
    setState(() {
      _carregando = false;
      _estoque = estoque;
      _erro = estoque == null
          ? 'Estoque inexistente ou sem permissão de acesso.'
          : resumo.erro;
      _atuais =
          resumo.dados?.atuais
              .where((a) => a.estoqueId == widget.id)
              .toList() ??
          [];
      _sensores = app.sensores.where((s) => s.estoqueId == widget.id).toList();
    });
  }

  Future<void> _abrir(String rota) async {
    final msg = await abrir(context, rota);
    if (!mounted) return;
    if (msg != null) setState(() => _mensagem = msg);
    setState(() => _versao++);
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final e = _estoque;

    if (e == null) {
      return TelaPadrao(
        modulo: ModuloAkron.estoques,
        tituloPagina: 'Estoque',
        children: [
          if (_carregando)
            const LinearProgressIndicator(minHeight: 2)
          else ...[
            const CabecalhoPagina(
              titulo: 'Estoque indisponível',
              modulo: ModuloAkron.estoques,
              acoes: [
                BotaoVoltar(padrao: '/estoques', rotulo: 'Voltar aos estoques'),
              ],
            ),
            FeedbackBox.erros([?_erro]),
          ],
        ],
      );
    }

    final avaliacao = e.condicao == CondicaoAmbiental.indisponivel
        ? 'Não há leituras válidas e recentes para avaliar.'
        : (e.sensoresAvaliados < e.sensoresAtivos
              ? 'Avaliação baseada em ${e.sensoresAvaliados} de ${e.sensoresAtivos} sensores ativos.'
              : 'Avaliação baseada em todos os sensores ativos.');

    Widget estado(String rotulo, Widget valor, String ajuda) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rotulo.toUpperCase(),
          style: TextStyle(
            fontSize: 11.5,
            letterSpacing: 0.6,
            fontWeight: FontWeight.w600,
            color: c.textoSuave,
          ),
        ),
        const SizedBox(height: 8),
        valor,
        const SizedBox(height: 8),
        Text(
          ajuda,
          style: TextStyle(fontSize: 12.5, color: c.textoSuave, height: 1.4),
        ),
      ],
    );

    return TelaPadrao(
      modulo: ModuloAkron.estoques,
      tituloPagina: e.nome,
      aoAtualizar: _carregar,
      children: [
        CabecalhoPagina(
          titulo: e.nome,
          subtitulo: [
            e.localizacao.isEmpty ? 'Localização não informada' : e.localizacao,
            e.descricao.isEmpty
                ? 'Acompanhamento ambiental do estoque.'
                : e.descricao,
          ].join('\n'),
          modulo: ModuloAkron.estoques,
          acoes: [
            const BotaoVoltar(
              padrao: '/estoques',
              rotulo: 'Voltar aos estoques',
            ),
            if (app.ehAdmin)
              ElevatedButton(
                onPressed: () => _abrir('/estoques/${e.id}/editar'),
                child: const Text('Editar estoque'),
              ),
          ],
        ),
        FeedbackBox.sucesso(_mensagem),
        if (_erro != null) FeedbackBox.erros([_erro!]),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 18),
          decoration: BoxDecoration(
            color: c.fundoCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.borda),
            boxShadow: c.sombra,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: corDaCondicao(context, e.condicao),
                    width: 4,
                  ),
                ),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TituloCartao('Estado do estoque'),
                  GradeResponsiva(
                    larguraMinima: 190,
                    maximoColunas: 4,
                    filhos: [
                      estado(
                        'Condição ambiental',
                        StatusBadge.condicao(e.condicao),
                        avaliacao,
                      ),
                      estado(
                        'Comunicação',
                        StatusBadge.estadoComunicacao(
                          e.comunicacao,
                          texto: e.comunicacaoTexto,
                        ),
                        'Sensores online: ${e.sensoresOnline} de ${e.sensoresAtivos}'
                            '${e.sensoresSemComunicacaoNomes.isEmpty ? '' : ' · Sem comunicação: ${e.sensoresSemComunicacaoNomes.join(', ')}'}',
                      ),
                      estado(
                        'Situação cadastral',
                        StatusBadge.ativo(ativo: e.ativo),
                        '${e.sensoresTotal} sensor(es) cadastrado(s)${e.demonstracao ? ' · Dados de demonstração' : ''}',
                      ),
                      estado(
                        'Alertas ativos',
                        Text(
                          '${e.alertasAtivos}',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            color: e.alertasAtivos > 0 ? c.alerta : c.texto,
                          ),
                        ),
                        '${e.alertasCriticosPendentes} crítico(s) pendente(s)',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton(
              onPressed: () => _abrir('/sensores?estoque_id=${e.id}'),
              child: const Text('Sensores do estoque'),
            ),
            OutlinedButton(
              onPressed: () => abrir(context, '/graficos?estoque_id=${e.id}'),
              child: const Text('Monitoramento'),
            ),
            if (app.ehAdmin && e.ativo)
              OutlinedButton(
                onPressed: () => _abrir('/sensores/novo?estoque_id=${e.id}'),
                child: const Text('Cadastrar sensor'),
              ),
          ],
        ),
        const SizedBox(height: 18),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Sensores e leituras atuais'),
              if (_atuais.isEmpty)
                const TextoVazio('Nenhum sensor cadastrado neste estoque.')
              else
                GradeResponsiva(
                  larguraMinima: 260,
                  maximoColunas: 3,
                  espaco: 12,
                  filhos: [
                    for (final a in _atuais)
                      CartaoLeituraAtual(
                        atual: a,
                        aoTocar: () => _abrir('/sensores/${a.sensorId}'),
                      ),
                  ],
                ),
            ],
          ),
        ),
        HistoricoEntidade(
          key: ValueKey('historico-estoque-${e.id}-$_versao'),
          estoqueId: e.id,
          sensores: _sensores,
          nomeArquivo: 'estoque-${e.id}',
        ),
      ],
    );
  }
}
