import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/estoque.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/grade.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';

/// Cor da borda lateral de um estoque conforme a condição ambiental.
Color corDaCondicao(BuildContext context, CondicaoAmbiental condicao) {
  final c = context.cores;
  return switch (condicao) {
    CondicaoAmbiental.normal => c.sucesso,
    CondicaoAmbiental.atencao => c.alerta,
    CondicaoAmbiental.critico => c.erro,
    CondicaoAmbiental.indisponivel => c.bordaForte,
  };
}

/// Estoques — equivale a estoques/listar.php: cartões com condição ambiental,
/// comunicação e situação cadastral separadas, sensores online e alertas.
class EstoquesScreen extends StatefulWidget {
  const EstoquesScreen({super.key});

  @override
  State<EstoquesScreen> createState() => _EstoquesScreenState();
}

class _EstoquesScreenState extends State<EstoquesScreen> {
  bool _carregando = true;
  List<String> _erros = [];
  String? _mensagem;

  @override
  void initState() {
    super.initState();
    _mensagem = context.read<AppState>().consumirMensagem();
    _carregar();
  }

  Future<void> _carregar() async {
    final r = await context.read<AppState>().carregarEstoques();
    if (!mounted) return;
    setState(() {
      _carregando = false;
      _erros = r.erros;
    });
  }

  Future<void> _abrir(String rota) async {
    final msg = await abrir(context, rota);
    if (!mounted) return;
    if (msg != null) setState(() => _mensagem = msg);
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final estoques = app.estoques;

    return TelaPadrao(
      modulo: ModuloAkron.estoques,
      tituloPagina: 'Estoques',
      aoAtualizar: _carregar,
      children: [
        CabecalhoPagina(
          titulo: 'Estoques',
          subtitulo:
              'Acompanhe as condições ambientais dos estoques autorizados. Cada cartão separa '
              'a condição ambiental, a comunicação dos sensores e a situação cadastral.',
          modulo: ModuloAkron.estoques,
          acoes: [
            const BotaoVoltar(padrao: '/painel'),
            if (app.ehAdmin)
              ElevatedButton(
                onPressed: () => _abrir('/estoques/novo'),
                child: const Text('Cadastrar estoque'),
              ),
          ],
        ),
        FeedbackBox.sucesso(_mensagem),
        FeedbackBox.erros(_erros),
        if (_carregando) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 16),
        ],
        if (!_carregando && estoques.isEmpty)
          TextoVazio(
            app.ehAdmin
                ? 'Nenhum estoque cadastrado. Use "Cadastrar estoque" para começar.'
                : 'Nenhum estoque autorizado para a sua conta. Fale com um administrador.',
          ),
        GradeResponsiva(
          larguraMinima: 300,
          maximoColunas: 3,
          espaco: 18,
          filhos: [
            for (final e in estoques)
              CartaoEstoque(
                estoque: e,
                ehAdmin: app.ehAdmin,
                aoVerDetalhes: () => _abrir('/estoques/${e.id}'),
                aoEditar: () => _abrir('/estoques/${e.id}/editar'),
              ),
          ],
        ),
      ],
    );
  }
}

/// Cartão de um estoque na listagem.
class CartaoEstoque extends StatelessWidget {
  const CartaoEstoque({
    super.key,
    required this.estoque,
    required this.ehAdmin,
    required this.aoVerDetalhes,
    required this.aoEditar,
  });

  final Estoque estoque;
  final bool ehAdmin;
  final VoidCallback aoVerDetalhes;
  final VoidCallback aoEditar;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final e = estoque;
    final inativos = e.sensoresTotal - e.sensoresAtivos;

    Widget linha(String rotulo, Widget badge) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 136,
            child: Text(
              rotulo,
              style: TextStyle(color: c.textoSuave, fontSize: 13.5),
            ),
          ),
          Flexible(child: badge),
        ],
      ),
    );

    return Opacity(
      opacity: e.ativo ? 1 : 0.85,
      child: Container(
        decoration: BoxDecoration(
          color: e.ativo
              ? c.fundoCard
              : Color.alphaBlend(
                  c.fundoCardAlt.withValues(alpha: 0.4),
                  c.fundoCard,
                ),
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
            padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
            // spaceBetween: os botões ficam alinhados no rodapé dos cartões da mesma linha.
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            e.nome,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.w600,
                              fontSize: 18,
                              color: c.link,
                            ),
                          ),
                        ),
                        if (e.demonstracao) ...[
                          const SizedBox(width: 8),
                          const StatusBadge(
                            texto: 'Demonstração',
                            tom: TomBadge.neutro,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      e.localizacao.isEmpty
                          ? 'Localização não informada'
                          : e.localizacao,
                      style: TextStyle(color: c.textoSuave, fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: c.borda),
                    const SizedBox(height: 10),
                    linha(
                      'Condição ambiental',
                      StatusBadge.condicao(e.condicao),
                    ),
                    linha(
                      'Comunicação',
                      StatusBadge.estadoComunicacao(
                        e.comunicacao,
                        texto: e.comunicacaoTexto,
                      ),
                    ),
                    linha(
                      'Situação cadastral',
                      StatusBadge.ativo(ativo: e.ativo),
                    ),
                    const SizedBox(height: 10),
                    Divider(height: 1, color: c.borda),
                    const SizedBox(height: 12),
                    if (e.sensoresTotal == 0)
                      Text(
                        'Nenhum sensor cadastrado neste estoque.',
                        style: TextStyle(
                          color: c.textoSuave,
                          fontStyle: FontStyle.italic,
                        ),
                      )
                    else if (e.sensoresAtivos == 0)
                      Text(
                        'Nenhum sensor ativo ($inativos inativo(s)).',
                        style: TextStyle(
                          color: c.textoSuave,
                          fontStyle: FontStyle.italic,
                        ),
                      )
                    else
                      Text.rich(
                        TextSpan(
                          style: TextStyle(color: c.texto, fontSize: 14),
                          children: [
                            const TextSpan(
                              text: 'Sensores online: ',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text:
                                  '${e.sensoresOnline} de ${e.sensoresAtivos}',
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          'Alertas ativos: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: c.texto,
                          ),
                        ),
                        _Contador(valor: e.alertasAtivos),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: aoVerDetalhes,
                        child: const Text('Ver detalhes'),
                      ),
                    ),
                    if (ehAdmin) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: aoEditar,
                          child: const Text('Editar estoque'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Número de alertas em uma pílula (âmbar quando há alertas).
class _Contador extends StatelessWidget {
  const _Contador({required this.valor});

  final int valor;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final ativo = valor > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: ativo ? c.alertaFundo : c.fundoCardAlt,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        '$valor',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: ativo ? c.alerta : c.textoSuave,
        ),
      ),
    );
  }
}
