import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../navegacao/modulos.dart';
import '../../state/app_state.dart';
import '../../state/tema_controller.dart';
import '../../theme/cores.dart';
import '../../widgets/avatar_usuario.dart';
import '../../widgets/botoes.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_senha.dart';
import '../../widgets/campos.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/grade.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tela_padrao.dart';

/// Configurações pessoais — equivale a usuarios/perfil.php (revisão 4.0):
/// Perfil (foto e nome), Aparência (tema salvo na hora), Segurança (senha) e
/// Acessos (estoques autorizados). Perfil de acesso, status e estoques NÃO
/// podem ser alterados aqui — a API recusa esses campos.
class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  final _nome = TextEditingController();
  final _senhaAtual = TextEditingController();
  final _senha = TextEditingController();
  final _confirmar = TextEditingController();

  final _chavePerfil = GlobalKey();
  final _chaveAparencia = GlobalKey();
  final _chaveSeguranca = GlobalKey();
  final _chaveAcessos = GlobalKey();

  Uint8List? _novaFoto;
  String? _nomeNovaFoto;
  bool _removerFoto = false;
  bool _senhaAberta = false;
  bool _salvando = false;
  ResultadoOperacao? _resultado;
  String? _avisoTema;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _nome.text = app.usuarioLogado?.nome ?? '';
    app.carregarEstoques();
    app.carregarConta().then((r) {
      if (mounted && r.ok && _nome.text.trim().isEmpty) {
        _nome.text = r.dados!.nome;
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_nome, _senhaAtual, _senha, _confirmar]) {
      c.dispose();
    }
    super.dispose();
  }

  void _irPara(GlobalKey chave) {
    final ctx = chave.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        alignment: 0.02,
      );
    }
  }

  Future<void> _escolherFoto() async {
    final arquivo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (arquivo == null || !mounted) return;
    final bytes = await arquivo.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 2 * 1024 * 1024) {
      setState(
        () => _resultado = const ResultadoOperacao(
          erros: ['Envie uma imagem JPG ou PNG de até 2 MB.'],
        ),
      );
      return;
    }
    setState(() {
      _novaFoto = bytes;
      _nomeNovaFoto = arquivo.name;
      _removerFoto = false;
    });
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    final r = await context.read<AppState>().salvarConta(
      nome: _nome.text,
      senhaAtual: _senhaAtual.text,
      senha: _senha.text,
      confirmarSenha: _confirmar.text,
      foto: _novaFoto,
      nomeArquivoFoto: _nomeNovaFoto,
      removerFoto: _removerFoto,
    );
    if (!mounted) return;
    setState(() {
      _salvando = false;
      _resultado = r;
      if (!r.temErro) {
        _novaFoto = null;
        _nomeNovaFoto = null;
        _removerFoto = false;
        _senhaAtual.clear();
        _senha.clear();
        _confirmar.clear();
        _senhaAberta = false;
      }
    });
  }

  void _cancelar() {
    setState(() {
      _nome.text = context.read<AppState>().usuarioLogado?.nome ?? '';
      _novaFoto = null;
      _nomeNovaFoto = null;
      _removerFoto = false;
      _senhaAtual.clear();
      _senha.clear();
      _confirmar.clear();
      _senhaAberta = false;
      _resultado = null;
    });
  }

  Future<void> _escolherTema(String chave) async {
    final tema = context.read<TemaController>();
    final app = context.read<AppState>();
    await tema.aplicarDaConta(chave);
    final r = await app.salvarTemaDaConta(chave);
    if (!mounted) return;
    setState(() => _avisoTema = r.temErro ? r.erros.first : null);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final tema = context.watch<TemaController>();
    final c = context.cores;
    final u = app.usuarioLogado;
    if (u == null) return const SizedBox.shrink();
    final acento = ModuloAkron.pessoal.acento(context);
    final fotoExibida = _removerFoto ? null : (_novaFoto ?? u.foto);
    final estoquesPermitidos = u.ehAdmin
        ? app.estoques
        : app.estoques.where((e) => u.estoqueIds.contains(e.id)).toList();

    return TelaPadrao(
      modulo: ModuloAkron.pessoal,
      children: [
        const CabecalhoPagina(
          titulo: 'Configurações pessoais',
          subtitulo:
              'Gerencie seu perfil, a aparência do sistema, a segurança da conta e seus acessos.',
          modulo: ModuloAkron.pessoal,
          acoes: [BotaoVoltar(padrao: '/painel')],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (rotulo, icone, chave) in [
              ('Perfil', Icons.person_outline, _chavePerfil),
              ('Aparência', Icons.palette_outlined, _chaveAparencia),
              ('Segurança', Icons.shield_outlined, _chaveSeguranca),
              ('Acessos', Icons.key_outlined, _chaveAcessos),
            ])
              ActionChip(
                avatar: Icon(icone, size: 17, color: c.textoSuave),
                label: Text(rotulo),
                onPressed: () => _irPara(chave),
              ),
          ],
        ),
        const SizedBox(height: 18),
        AreaFeedback(resultado: _resultado),
        _Secao(
          key: _chavePerfil,
          icone: Icons.person_outline,
          titulo: 'Perfil',
          descricao: 'Sua foto e o nome exibido no sistema.',
          children: [
            Wrap(
              spacing: 24,
              runSpacing: 16,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AvatarUsuario(
                  nome: u.nome,
                  foto: fotoExibida,
                  tamanho: 110,
                  corBorda: acento,
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u.nome,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          StatusBadge(texto: u.tipo.label, tom: TomBadge.info),
                          StatusBadge.ativo(ativo: u.ativo),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: _escolherFoto,
                            child: const Text('Alterar foto'),
                          ),
                          if (_novaFoto != null)
                            OutlinedButton(
                              onPressed: () => setState(() {
                                _novaFoto = null;
                                _nomeNovaFoto = null;
                              }),
                              child: const Text('Cancelar nova foto'),
                            )
                          else if (u.foto != null && !_removerFoto)
                            OutlinedButton(
                              onPressed: () =>
                                  setState(() => _removerFoto = true),
                              child: const Text('Remover foto'),
                            )
                          else if (_removerFoto)
                            OutlinedButton(
                              onPressed: () =>
                                  setState(() => _removerFoto = false),
                              child: const Text('Manter foto atual'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _novaFoto != null
                            ? 'Prévia da nova foto. Ela só é enviada ao tocar em "Salvar alterações".'
                            : (_removerFoto
                                  ? 'A foto será removida ao tocar em "Salvar alterações".'
                                  : 'JPG ou PNG, até 2 MB. A imagem só é enviada ao tocar em "Salvar alterações".'),
                        style: TextStyle(color: c.textoSuave, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _nome,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Nome completo *',
                counterText: '',
                floatingLabelBehavior: FloatingLabelBehavior.always,
              ),
            ),
            const SizedBox(height: 18),
            Divider(height: 1, color: c.borda),
            const SizedBox(height: 12),
            LinhaDado(rotulo: 'Login', texto: u.login),
            LinhaDado(
              rotulo: 'Conta criada em',
              texto: DateFormat('dd/MM/yyyy').format(u.criadoEm),
            ),
            LinhaDado(
              rotulo: 'Estoques autorizados',
              texto: u.ehAdmin
                  ? 'Todos'
                  : (estoquesPermitidos.isEmpty
                        ? 'Nenhum'
                        : estoquesPermitidos.map((e) => e.nome).join(', ')),
            ),
          ],
        ),
        _Secao(
          key: _chaveAparencia,
          icone: Icons.palette_outlined,
          titulo: 'Aparência',
          descricao:
              'O tema vale para todas as páginas e fica salvo na sua conta.',
          children: [
            GradeResponsiva(
              larguraMinima: 200,
              maximoColunas: 3,
              espaco: 14,
              filhos: [
                for (final (chave, nome, descricao, icone) in const [
                  (
                    'claro',
                    'Claro',
                    'Fundo claro, ideal para ambientes iluminados.',
                    Icons.light_mode_outlined,
                  ),
                  (
                    'escuro',
                    'Escuro',
                    'Fundo escuro, mais confortável com pouca luz.',
                    Icons.dark_mode_outlined,
                  ),
                  (
                    'automatico',
                    'Automático',
                    'Acompanha a configuração do seu dispositivo.',
                    Icons.computer_outlined,
                  ),
                ])
                  _OpcaoTema(
                    chave: chave,
                    nome: nome,
                    descricao: descricao,
                    icone: icone,
                    selecionado: tema.chaveConta == chave,
                    acento: acento,
                    aoEscolher: () => _escolherTema(chave),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Ao escolher, o tema é aplicado e salvo na hora.',
              style: TextStyle(color: c.textoSuave, fontSize: 13),
            ),
            if (_avisoTema != null) ...[
              const SizedBox(height: 10),
              FeedbackBox.aviso(
                'O tema foi aplicado neste aparelho, mas não foi salvo na conta: $_avisoTema',
              ),
            ],
          ],
        ),
        _Secao(
          key: _chaveSeguranca,
          icone: Icons.shield_outlined,
          titulo: 'Segurança',
          descricao:
              'Altere sua senha. Deixe os campos vazios para manter a atual.',
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.borda),
              ),
              // Material próprio: o efeito de toque aparece sobre o cartão.
              child: Material(
                type: MaterialType.transparency,
                child: Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: ValueKey('senha-$_senhaAberta'),
                    initiallyExpanded: _senhaAberta,
                    onExpansionChanged: (v) => _senhaAberta = v,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      'Alterar senha',
                      style: TextStyle(
                        color: c.link,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      CampoSenha(
                        controller: _senhaAtual,
                        rotulo: 'Senha atual',
                      ),
                      const SizedBox(height: 14),
                      LinhaResponsiva(
                        filhos: [
                          CampoSenha(controller: _senha, rotulo: 'Nova senha'),
                          CampoSenha(
                            controller: _confirmar,
                            rotulo: 'Confirmar nova senha',
                            textInputAction: TextInputAction.done,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Mín. 8 caracteres, com maiúscula, minúscula, número e caractere especial.',
                          style: TextStyle(color: c.textoSuave, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            BotaoPrincipal(
              texto: 'Salvar alterações',
              ocupado: _salvando,
              aoPressionar: _salvar,
            ),
            OutlinedButton(onPressed: _cancelar, child: const Text('Cancelar')),
          ],
        ),
        const SizedBox(height: 22),
        _Secao(
          key: _chaveAcessos,
          icone: Icons.key_outlined,
          titulo: 'Acessos',
          descricao: 'Estoques que você pode consultar.',
          children: [
            Text(
              u.ehAdmin
                  ? 'Administradores têm acesso a todos os estoques cadastrados.'
                  : 'Somente um administrador pode alterar os estoques autorizados.',
              style: TextStyle(color: c.texto, fontSize: 14),
            ),
            const SizedBox(height: 14),
            if (estoquesPermitidos.isEmpty)
              Text(
                'Nenhum estoque autorizado para a sua conta.',
                style: TextStyle(
                  color: c.textoSuave,
                  fontStyle: FontStyle.italic,
                ),
              )
            else
              GradeResponsiva(
                larguraMinima: 200,
                maximoColunas: 4,
                espaco: 12,
                filhos: [
                  for (final e in estoquesPermitidos)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.borda),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.nome,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.texto,
                            ),
                          ),
                          if (e.localizacao.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              e.localizacao,
                              style: TextStyle(
                                color: c.textoSuave,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// Seção das configurações: ícone com a cor do módulo, título e descrição.
class _Secao extends StatelessWidget {
  const _Secao({
    super.key,
    required this.icone,
    required this.titulo,
    required this.descricao,
    required this.children,
  });

  final IconData icone;
  final String titulo;
  final String descricao;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconeModulo(
                icone: icone,
                cor: ModuloAkron.pessoal.acento(context),
                tamanho: 40,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      descricao,
                      style: TextStyle(color: c.textoSuave, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: c.borda),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }
}

/// Cartão de escolha do tema, com uma miniatura do visual.
class _OpcaoTema extends StatelessWidget {
  const _OpcaoTema({
    required this.chave,
    required this.nome,
    required this.descricao,
    required this.icone,
    required this.selecionado,
    required this.acento,
    required this.aoEscolher,
  });

  final String chave;
  final String nome;
  final String descricao;
  final IconData icone;
  final bool selecionado;
  final Color acento;
  final VoidCallback aoEscolher;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    Widget miniatura(Color fundo, Color cartao, Color borda) => Container(
      height: 70,
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borda),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: cartao,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: borda),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: cartao,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: borda),
              ),
            ),
          ),
        ],
      ),
    );

    const claro = AkronCores.claro;
    const escuro = AkronCores.escuro;
    final previa = switch (chave) {
      'claro' => miniatura(claro.fundo, claro.fundoCard, claro.borda),
      'escuro' => miniatura(escuro.fundo, escuro.fundoCard, escuro.borda),
      _ => Row(
        children: [
          Expanded(child: miniatura(claro.fundo, claro.fundoCard, claro.borda)),
          Expanded(
            child: miniatura(escuro.fundo, escuro.fundoCard, escuro.borda),
          ),
        ],
      ),
    };

    return Semantics(
      selected: selecionado,
      button: true,
      label: 'Tema $nome. $descricao',
      excludeSemantics: true,
      child: Material(
        color: c.fundoCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selecionado ? acento : c.borda,
            width: selecionado ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoEscolher,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    previa,
                    if (selecionado)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Icon(
                          Icons.check_circle,
                          color: acento,
                          size: 20,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(icone, size: 16, color: c.texto),
                    const SizedBox(width: 6),
                    Text(
                      nome,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: c.texto,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  descricao,
                  style: TextStyle(color: c.textoSuave, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
