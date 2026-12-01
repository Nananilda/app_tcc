import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/botoes.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_selecao.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/section_card.dart';
import '../../widgets/tela_padrao.dart';

/// Desativar usuário — equivale a usuarios/excluir.php (modo desativar): o
/// acesso é bloqueado e os registros de reconhecimento, resolução e auditoria
/// são preservados. Confirmação em duas etapas.
class UsuarioDesativarScreen extends StatefulWidget {
  const UsuarioDesativarScreen({super.key, this.id});

  final int? id;

  @override
  State<UsuarioDesativarScreen> createState() => _UsuarioDesativarScreenState();
}

class _UsuarioDesativarScreenState extends State<UsuarioDesativarScreen> {
  int? _usuarioId;
  bool _confirmando = false;
  bool _enviando = false;
  ResultadoOperacao? _resultado;

  @override
  void initState() {
    super.initState();
    _usuarioId = widget.id;
    final app = context.read<AppState>();
    if (app.usuarios.isEmpty) app.carregarUsuarios();
  }

  Future<void> _desativar() async {
    if (_usuarioId == null) return;
    setState(() => _enviando = true);
    final r = await context.read<AppState>().desativarUsuario(_usuarioId!);
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _confirmando = false;
    });
    if (r.temErro) {
      setState(() => _resultado = r);
      return;
    }
    voltar(context, padrao: '/usuarios', mensagem: r.mensagem);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    // Não se desativa a própria conta nem o administrador principal.
    final opcoes = app.usuarios
        .where(
          (u) => u.id != app.usuarioLogado?.id && !u.administradorPrincipal,
        )
        .toList();
    final selecionado = opcoes.where((u) => u.id == _usuarioId).firstOrNull;

    return TelaPadrao(
      modulo: ModuloAkron.usuarios,
      tituloPagina: 'Desativar usuário',
      larguraMaxima: 860,
      children: [
        const CabecalhoPagina(
          titulo: 'Desativar usuário',
          subtitulo:
              'O acesso será bloqueado. Os registros de reconhecimento, resolução e auditoria serão preservados.',
          modulo: ModuloAkron.usuarios,
        ),
        AreaFeedback(resultado: _resultado),
        SectionCard(
          corBorda: c.erroBorda,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampoSelecao<int>(
                rotulo: 'Usuário *',
                valor: selecionado?.id,
                dica: 'Selecione o usuário',
                itens: [
                  for (final u in opcoes)
                    DropdownMenuItem(
                      value: u.id,
                      child: Text('${u.nome} · ${u.login} (${u.status.chave})'),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _usuarioId = v;
                  _confirmando = false;
                }),
              ),
              if (selecionado != null && !selecionado.ativo) ...[
                const SizedBox(height: 12),
                FeedbackBox.aviso('Esta conta já está inativa.'),
              ],
              if (_confirmando) ...[
                const SizedBox(height: 16),
                FeedbackBox.aviso(
                  'Desativar ${selecionado?.nome ?? 'o usuário'}? O acesso ao sistema será '
                  'bloqueado; o histórico é preservado.',
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (!_confirmando)
                    BotaoPerigo(
                      texto: 'Desativar usuário',
                      aoPressionar: selecionado == null || !selecionado.ativo
                          ? null
                          : () => setState(() => _confirmando = true),
                    )
                  else
                    BotaoPerigo(
                      texto: 'Confirmar desativação',
                      ocupado: _enviando,
                      aoPressionar: _desativar,
                    ),
                  if (_confirmando)
                    OutlinedButton(
                      onPressed: () => setState(() => _confirmando = false),
                      child: const Text('Cancelar'),
                    )
                  else
                    const BotaoCancelar(padrao: '/usuarios'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
