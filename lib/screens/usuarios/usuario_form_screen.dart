import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/usuario.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/avatar_usuario.dart';
import '../../widgets/botoes.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_senha.dart';
import '../../widgets/campos.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/section_card.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';
import 'campos_acesso_usuario.dart';
import 'selecao_estoques_usuario.dart';

/// Regras da senha (as mesmas de `validarSenha()` no servidor).
List<String> regrasDaSenha(String senha) => [
  if (senha.length < 8) 'Mínimo 8 caracteres.',
  if (!RegExp('[A-Z]').hasMatch(senha)) 'Pelo menos uma letra maiúscula.',
  if (!RegExp('[a-z]').hasMatch(senha)) 'Pelo menos uma letra minúscula.',
  if (!RegExp('[0-9]').hasMatch(senha)) 'Pelo menos um número.',
  if (!RegExp(r'[\W_]').hasMatch(senha)) 'Pelo menos um caractere especial.',
];

/// Cadastro ([id] nulo) ou edição de usuário — equivale a usuarios/cadastro.php
/// e usuarios/editar.php: dados, senha, nível de acesso e estoques autorizados.
class UsuarioFormScreen extends StatefulWidget {
  const UsuarioFormScreen({super.key, this.id});

  final int? id;

  @override
  State<UsuarioFormScreen> createState() => _UsuarioFormScreenState();
}

class _UsuarioFormScreenState extends State<UsuarioFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _login = TextEditingController();
  final _senha = TextEditingController();
  final _confirmar = TextEditingController();
  TipoUsuario _tipo = TipoUsuario.usuario;
  StatusConta _status = StatusConta.ativo;
  Set<int> _estoques = {};
  Usuario? _usuario;

  bool _carregando = true;
  bool _salvando = false;
  ResultadoOperacao? _resultado;

  bool get _editando => widget.id != null;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    for (final c in [_nome, _login, _senha, _confirmar]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _carregar() async {
    final app = context.read<AppState>();
    app.carregarEstoques();
    if (_editando) {
      if (!app.usuarios.any((u) => u.id == widget.id)) {
        await app.carregarUsuarios();
      }
      if (!mounted) return;
      final u = app.usuarios.where((u) => u.id == widget.id).firstOrNull;
      if (u == null) {
        _resultado = const ResultadoOperacao(
          erros: ['Usuário não encontrado.'],
        );
      } else {
        _usuario = u;
        _nome.text = u.nome;
        _login.text = u.login;
        _tipo = u.tipo;
        _status = u.status;
        _estoques = {...u.estoqueIds};
      }
    }
    if (mounted) setState(() => _carregando = false);
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    final app = context.read<AppState>();
    final r = _editando
        ? await app.atualizarUsuario(
            id: widget.id!,
            nome: _nome.text,
            login: _login.text,
            tipo: _tipo,
            status: _status,
            senha: _senha.text,
            confirmarSenha: _confirmar.text,
            estoqueIds: _tipo == TipoUsuario.admin ? null : _estoques.toList(),
          )
        : await app.cadastrarUsuario(
            nome: _nome.text,
            login: _login.text,
            senha: _senha.text,
            confirmar: _confirmar.text,
            tipo: _tipo,
            status: _status,
            estoqueIds: _tipo == TipoUsuario.admin
                ? const []
                : _estoques.toList(),
          );
    if (!mounted) return;
    setState(() => _salvando = false);
    if (r.temErro) {
      setState(() => _resultado = r);
      return;
    }
    voltar(context, padrao: '/usuarios', mensagem: r.mensagem);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final titulo = _editando ? 'Editar usuário' : 'Cadastrar usuário';
    final protegido = _usuario?.administradorPrincipal ?? false;
    final ehVoce =
        _usuario != null &&
        _usuario!.id == context.watch<AppState>().usuarioLogado?.id;

    String? validarSenha(String? v) {
      final senha = v ?? '';
      if (_editando && senha.isEmpty && _confirmar.text.isEmpty) return null;
      final regras = regrasDaSenha(senha);
      return regras.isEmpty ? null : regras.join(' ');
    }

    Widget divisor() => Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Divider(height: 1, color: c.borda),
    );

    return TelaPadrao(
      modulo: ModuloAkron.usuarios,
      tituloPagina: titulo,
      children: [
        CabecalhoPagina(
          titulo: titulo,
          subtitulo: _editando
              ? 'Altere os dados, o perfil, a situação da conta e os estoques autorizados.'
              : 'Crie a conta, defina o perfil e selecione os estoques autorizados.',
          modulo: ModuloAkron.usuarios,
        ),
        AreaFeedback(resultado: _resultado),
        if (protegido)
          FeedbackBox.aviso(
            'Administrador principal protegido: o perfil e a situação desta conta não podem ser alterados.',
          ),
        if (_carregando)
          const LinearProgressIndicator(minHeight: 2)
        else if (!_editando || _usuario != null)
          SectionCard(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_editando) ...[
                    const TituloCartao('Editar dados'),
                    AvatarUsuario(
                      nome: _usuario!.nome,
                      foto: _usuario!.foto,
                      tamanho: 44,
                    ),
                    const SizedBox(height: 10),
                  ],
                  const RotuloSecao('Dados do usuário'),
                  LinhaResponsiva(
                    larguraMinima: 200,
                    filhos: [
                      if (_editando)
                        TextFormField(
                          initialValue: '${_usuario!.id}',
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'ID',
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                          ),
                        ),
                      TextFormField(
                        controller: _nome,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Nome Completo *',
                          hintText: 'Ex: João da Silva',
                          counterText: '',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                        validator: (v) => (v ?? '').trim().length < 3
                            ? 'Informe o nome completo.'
                            : null,
                      ),
                      TextFormField(
                        controller: _login,
                        maxLength: 50,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Login *',
                          hintText: 'joao.silva',
                          counterText: '',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                        validator: (v) =>
                            RegExp(
                              r'^[a-zA-Z0-9._\-]{3,50}$',
                            ).hasMatch((v ?? '').trim())
                            ? null
                            : 'Use de 3 a 50 letras, números, ponto, hífen ou sublinhado.',
                      ),
                    ],
                  ),
                  divisor(),
                  RotuloSecao(
                    _editando
                        ? 'Nova senha (opcional)'
                        : 'Credencial de acesso',
                  ),
                  LinhaResponsiva(
                    filhos: [
                      CampoSenha(
                        controller: _senha,
                        rotulo: _editando ? 'Nova Senha' : 'Senha *',
                        dica: _editando
                            ? 'Deixe em branco para manter a atual'
                            : 'Mín. 8 caracteres',
                        validator: validarSenha,
                      ),
                      CampoSenha(
                        controller: _confirmar,
                        rotulo: _editando
                            ? 'Confirmar Nova Senha'
                            : 'Confirmar Senha *',
                        dica: _editando
                            ? 'Repita a nova senha'
                            : 'Repita a senha',
                        validator: (v) => (v ?? '') != _senha.text
                            ? 'As senhas não coincidem.'
                            : null,
                        textInputAction: TextInputAction.done,
                      ),
                    ],
                  ),
                  DicaCampo(
                    _editando
                        ? 'Mín. 8 caracteres, maiúscula, minúscula, número e especial.'
                        : 'Deve conter maiúscula, minúscula, número e caractere especial.',
                  ),
                  divisor(),
                  const RotuloSecao('Nível de acesso'),
                  IgnorePointer(
                    ignoring: protegido || ehVoce,
                    child: Opacity(
                      opacity: protegido || ehVoce ? 0.6 : 1,
                      child: CamposAcessoUsuario(
                        tipo: _tipo,
                        status: _status,
                        explicarTipo: !_editando,
                        dicaStatus: _editando
                            ? 'Usuários inativos não podem acessar o sistema.'
                            : null,
                        aoMudarTipo: (t) => setState(() => _tipo = t),
                        aoMudarStatus: (s) => setState(() => _status = s),
                      ),
                    ),
                  ),
                  divisor(),
                  SelecaoEstoquesUsuario(
                    tipo: _tipo,
                    selecionados: _estoques,
                    aoMudar: (novo) => setState(() => _estoques = novo),
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      BotaoPrincipal(
                        texto: _editando
                            ? 'Salvar alterações'
                            : 'Cadastrar usuário',
                        ocupado: _salvando,
                        aoPressionar: _salvar,
                      ),
                      const BotaoCancelar(padrao: '/usuarios'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (_editando &&
            _usuario != null &&
            _usuario!.ativo &&
            !protegido &&
            !ehVoce)
          SectionCard(
            corBorda: c.erroBorda,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Desativar',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: c.erro,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Desativar bloqueia o acesso e preserva o histórico. A exclusão definitiva '
                  '(só para contas sem histórico) é feita pelo sistema web.',
                  style: TextStyle(
                    color: c.textoSuave,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () =>
                      abrir(context, '/usuarios/${widget.id}/desativar'),
                  child: const Text('Desativar usuário'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
