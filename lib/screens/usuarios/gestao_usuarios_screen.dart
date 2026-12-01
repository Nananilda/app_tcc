import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/usuario.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/avatar_usuario.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/grade.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';

/// Usuários — equivale a usuarios/gestao_usuarios.php: cartões com foto,
/// nome, login e perfil, situação e estoques autorizados, com Editar e
/// Desativar. O administrador principal é protegido.
class GestaoUsuariosScreen extends StatefulWidget {
  const GestaoUsuariosScreen({super.key});

  @override
  State<GestaoUsuariosScreen> createState() => _GestaoUsuariosScreenState();
}

class _GestaoUsuariosScreenState extends State<GestaoUsuariosScreen> {
  bool _carregando = true;
  List<String> _erros = [];
  String? _mensagem;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _mensagem = app.consumirMensagem();
    app.carregarEstoques();
    _carregar();
  }

  Future<void> _carregar() async {
    final r = await context.read<AppState>().carregarUsuarios();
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
    final nomesEstoques = {for (final e in app.estoques) e.id: e.nome};

    return TelaPadrao(
      modulo: ModuloAkron.usuarios,
      tituloPagina: 'Usuários',
      aoAtualizar: _carregar,
      children: [
        CabecalhoPagina(
          titulo: 'Usuários',
          subtitulo: 'Gerencie os perfis e o acesso aos estoques.',
          modulo: ModuloAkron.usuarios,
          acoes: [
            const BotaoVoltar(padrao: '/painel'),
            ElevatedButton(
              onPressed: () => _abrir('/usuarios/cadastro'),
              child: const Text('Cadastrar usuário'),
            ),
          ],
        ),
        FeedbackBox.sucesso(_mensagem),
        FeedbackBox.erros(_erros),
        if (_carregando) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 16),
        ],
        if (!_carregando && app.usuarios.isEmpty)
          const TextoVazio('Nenhum usuário cadastrado.'),
        GradeResponsiva(
          larguraMinima: 280,
          maximoColunas: 3,
          espaco: 18,
          filhos: [
            for (final u in app.usuarios)
              _CartaoUsuario(
                usuario: u,
                ehVoce: u.id == app.usuarioLogado?.id,
                estoques: u.ehAdmin
                    ? 'Todos os estoques'
                    : (u.estoqueIds.isEmpty
                          ? 'Nenhum estoque'
                          : u.estoqueIds
                                .map((id) => nomesEstoques[id] ?? 'Estoque $id')
                                .join(', ')),
                aoEditar: () => _abrir('/usuarios/${u.id}/editar'),
                aoDesativar: () => _abrir('/usuarios/${u.id}/desativar'),
                aoMinhaConta: () => abrir(context, '/perfil'),
              ),
          ],
        ),
      ],
    );
  }
}

class _CartaoUsuario extends StatelessWidget {
  const _CartaoUsuario({
    required this.usuario,
    required this.ehVoce,
    required this.estoques,
    required this.aoEditar,
    required this.aoDesativar,
    required this.aoMinhaConta,
  });

  final Usuario usuario;
  final bool ehVoce;
  final String estoques;
  final VoidCallback aoEditar;
  final VoidCallback aoDesativar;
  final VoidCallback aoMinhaConta;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final u = usuario;

    Widget link(String texto, VoidCallback aoTocar, {bool perigo = false}) =>
        InkWell(
          onTap: aoTocar,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Text(
              texto,
              style: TextStyle(
                color: perigo ? c.erro : c.link,
                fontWeight: FontWeight.w600,
                fontSize: 14.5,
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: c.fundoCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
        boxShadow: c.sombra,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarUsuario(nome: u.nome, foto: u.foto, tamanho: 44),
          const SizedBox(height: 12),
          Text(
            u.nome,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.w600,
              fontSize: 17,
              color: c.texto,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${u.login} · ${u.tipo.label}',
            style: TextStyle(color: c.texto, fontSize: 14.5),
          ),
          const SizedBox(height: 12),
          StatusBadge.ativo(ativo: u.ativo),
          const SizedBox(height: 12),
          Text(
            'Estoques: $estoques',
            style: TextStyle(color: c.texto, fontSize: 14.5, height: 1.5),
          ),
          const SizedBox(height: 12),
          if (u.administradorPrincipal) ...[
            Text(
              'Administrador principal protegido.',
              style: TextStyle(color: c.textoSuave, fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (ehVoce) link('Minha conta', aoMinhaConta),
          ] else
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                if (ehVoce)
                  link('Minha conta', aoMinhaConta)
                else
                  link('Editar', aoEditar),
                if (!ehVoce && u.ativo)
                  link('Desativar', aoDesativar, perigo: true),
              ],
            ),
        ],
      ),
    );
  }
}
