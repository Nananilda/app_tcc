import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/estoque.dart';
import '../../models/sensor.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_selecao.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tabela_dados.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';

/// Sensores — equivale a listar_sensores.php nos dois modos:
/// - consulta (todos): última leitura e comunicação real de cada sensor;
/// - gestão (`?modo=gestao`, somente administrador): cadastrar, editar e
///   desativar. O servidor continua exigindo administrador nas ações.
class ListarSensoresScreen extends StatefulWidget {
  const ListarSensoresScreen({super.key, this.gestao = false, this.estoqueId});

  final bool gestao;
  final int? estoqueId;

  @override
  State<ListarSensoresScreen> createState() => _ListarSensoresScreenState();
}

class _ListarSensoresScreenState extends State<ListarSensoresScreen> {
  int? _estoqueId;
  bool _carregando = true;
  List<String> _erros = [];
  String? _mensagem;

  @override
  void initState() {
    super.initState();
    _estoqueId = widget.estoqueId;
    final app = context.read<AppState>();
    _mensagem = app.consumirMensagem();
    app.carregarEstoques();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final r = await context.read<AppState>().carregarSensores(
      estoqueId: _estoqueId,
    );
    if (!mounted) return;
    setState(() {
      _carregando = false;
      _erros = r.erros;
    });
  }

  /// Abre outra tela e, ao voltar com uma mensagem, mostra-a e recarrega.
  Future<void> _abrir(String rota) async {
    final msg = await abrir(context, rota);
    if (!mounted) return;
    if (msg != null) setState(() => _mensagem = msg);
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final gestao = widget.gestao && app.ehAdmin;
    final modulo = gestao ? ModuloAkron.sensores : ModuloAkron.consulta;
    final titulo = gestao ? 'Gestão de sensores' : 'Consulta de sensores';
    final sensores = app.sensores
        .where((s) => _estoqueId == null || s.estoqueId == _estoqueId)
        .toList();
    final data = DateFormat('dd/MM/yyyy HH:mm:ss');

    Widget acoesDaLinha(Sensor s) {
      Widget link(String texto, VoidCallback aoTocar, {bool perigo = false}) =>
          InkWell(
            onTap: aoTocar,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
              child: Text(
                texto,
                style: TextStyle(
                  color: perigo ? c.erro : c.link,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
          );
      return Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          link('Detalhes', () => _abrir('/sensores/${s.id}')),
          if (gestao) ...[
            link('Editar', () => _abrir('/sensores/${s.id}/editar')),
            if (s.ativo)
              link(
                'Desativar',
                () => _abrir('/sensores/${s.id}/desativar'),
                perigo: true,
              ),
          ],
        ],
      );
    }

    return TelaPadrao(
      modulo: modulo,
      tituloPagina: titulo,
      aoAtualizar: _carregar,
      children: [
        CabecalhoPagina(
          titulo: titulo,
          subtitulo: gestao
              ? 'Cadastre, edite e desative sensores. A situação cadastral é independente da comunicação.'
              : 'Consulte a última leitura e a comunicação real de cada sensor dos estoques autorizados.',
          modulo: modulo,
          acoes: [
            const BotaoVoltar(padrao: '/painel'),
            if (gestao)
              ElevatedButton(
                onPressed: () => _abrir(
                  '/sensores/novo${_estoqueId == null ? '' : '?estoque_id=$_estoqueId'}',
                ),
                child: const Text('Cadastrar sensor'),
              ),
          ],
        ),
        FeedbackBox.sucesso(_mensagem),
        SectionCard(
          padding: const EdgeInsets.all(18),
          child: Wrap(
            spacing: 14,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 320,
                child: CampoSelecao<int>(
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
                  onChanged: (v) => setState(
                    () => _estoqueId = (v == null || v == 0) ? null : v,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: _carregar,
                child: const Text('Filtrar'),
              ),
            ],
          ),
        ),
        FeedbackBox.erros(_erros),
        if (_carregando) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 16),
        ],
        SectionCard(
          child: sensores.isEmpty
              ? const TextoVazio(
                  'Nenhum sensor vinculado aos estoques selecionados.',
                )
              : TabelaDados(
                  colunas: const [
                    'Sensor',
                    'Estoque',
                    'Tipo',
                    'Última leitura',
                    'Situação cadastral',
                    'Comunicação',
                    'Ações',
                  ],
                  linhas: [
                    for (final s in sensores)
                      [
                        _Limitada(
                          190,
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.nome,
                                softWrap: true,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (s.localizacao != null)
                                Text(
                                  s.localizacao!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: c.textoSuave,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _Limitada(160, Text(s.estoqueNome ?? '')),
                        Text(s.tipo.label),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.ultimoValor == null
                                  ? 'Sem leitura'
                                  : formatarComUnidade(
                                      s.ultimoValor!,
                                      s.tipo.unidade,
                                    ),
                              style: TextStyle(
                                fontWeight: s.ultimoValor == null
                                    ? null
                                    : FontWeight.w700,
                              ),
                            ),
                            Text(
                              s.ultimaLeitura == null
                                  ? 'Não informado'
                                  : data.format(s.ultimaLeitura!),
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textoSuave,
                              ),
                            ),
                            if (s.leituraDesatualizada)
                              Text(
                                'Leitura desatualizada',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.alerta,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                        StatusBadge.ativo(ativo: s.ativo),
                        StatusBadge.comunicacao(s.comunicacao),
                        _Limitada(150, acoesDaLinha(s)),
                      ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// Limita a largura de uma célula da tabela (o texto quebra em linhas, como no web).
class _Limitada extends StatelessWidget {
  const _Limitada(this.largura, this.filho);

  final double largura;
  final Widget filho;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: largura),
    child: filho,
  );
}
