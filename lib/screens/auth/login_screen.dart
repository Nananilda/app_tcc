import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/akron_logo.dart';
import '../../widgets/botoes.dart';
import '../../widgets/conexao_servidor.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/section_card.dart';
import '../../widgets/tela_padrao.dart';

/// Tela de login — equivale a index.php do sistema web (revisão 4.0): marca
/// centralizada, cartão "Entrar no ÁKRON", ajuda "?" e as informações do
/// sistema no canto. Exclusivo do app: o indicador e o botão "Servidor", para
/// apontar o app para o endereço do sistema web.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _loginCtrl = TextEditingController();
  final _senhaCtrl = TextEditingController();
  bool _senhaVisivel = false;
  bool _carregando = false;
  String? _erro;
  String? _aviso; // ex.: "Sua sessão expirou. Entre novamente."

  @override
  void initState() {
    super.initState();
    // Se o app voltou ao login porque a sessão caiu, explica o motivo uma vez.
    final app = context.read<AppState>();
    _aviso = app.avisoLogin;
    app.limparAvisoLogin();
  }

  @override
  void dispose() {
    _loginCtrl.dispose();
    _senhaCtrl.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_carregando) return;
    if (!_formKey.currentState!.validate()) {
      setState(() => _erro = 'Preencha todos os campos.');
      return;
    }

    setState(() {
      _carregando = true;
      _erro = null;
      _aviso = null;
    });

    final resultado = await context.read<AppState>().login(
      _loginCtrl.text,
      _senhaCtrl.text,
    );
    if (!mounted) return;

    if (resultado.temErro) {
      setState(() {
        _erro = resultado.erros.first;
        _carregando = false;
      });
    } else {
      setState(() => _carregando = false);
      context.go('/painel');
    }
  }

  void _mostrarAjuda() {
    showDialog<void>(
      context: context,
      builder: (contexto) {
        final c = contexto.cores;
        final estilo = TextStyle(
          color: c.textoSuave,
          height: 1.5,
          fontSize: 14,
        );
        return AlertDialog(
          title: const Text('Conheça o ÁKRON'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monitore as condições ambientais dos seus estoques por meio de sensores conectados.',
                  style: estilo,
                ),
                const SizedBox(height: 10),
                Text(
                  'Acompanhe temperatura, umidade, qualidade do ar e índice UV, consulte históricos e relatórios e receba alertas quando as medições ultrapassarem os limites configurados.',
                  style: estilo,
                ),
                const SizedBox(height: 10),
                Text(
                  'Por segurança, após 5 tentativas de acesso malsucedidas em 15 minutos o acesso é bloqueado temporariamente e liberado automaticamente depois desse período.',
                  style: estilo,
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(contexto).pop(),
              child: const Text('Fechar explicação'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final textos = Theme.of(context).textTheme;
    final largura = MediaQuery.sizeOf(context).width;
    final largo = largura >= 760;

    final infoSistema = Column(
      crossAxisAlignment: largo
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.center,
      children: [
        Text(
          'ÁKRON',
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            color: c.texto,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Sistema de $descricaoSistema',
          textAlign: largo ? TextAlign.right : TextAlign.center,
          style: TextStyle(color: c.textoSuave, fontSize: 12.5),
        ),
        Text(
          'Versão $versaoSistema',
          style: TextStyle(color: c.textoSuave, fontSize: 12.5),
        ),
      ],
    );

    return Scaffold(
      body: Container(
        // Fundo em degradê radial (muda com o tema)
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.25,
            colors: [c.loginTopo, c.loginBase],
            stops: const [0, 0.7],
          ),
        ),
        // O rodapé (botão "?" e versão) fica no fluxo da página: no fim da tela
        // quando sobra espaço e logo abaixo do cartão quando não sobra (erro de
        // login, janela baixa, teclado aberto) — nunca por cima do formulário.
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, area) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: area.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox.shrink(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 40, 20, largo ? 24 : 16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AkronLogo.completa(altura: largo ? 172 : 136),
                            const SizedBox(height: 14),
                            Text(
                              'Visão de ponta a ponta para sua operação',
                              textAlign: TextAlign.center,
                              style: textos.bodyMedium?.copyWith(
                                color: c.textoSuave,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(height: 26),
                            SectionCard(
                              margin: EdgeInsets.zero,
                              padding: const EdgeInsets.fromLTRB(
                                26,
                                26,
                                26,
                                22,
                              ),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Semantics(
                                      header: true,
                                      child: Text(
                                        'Entrar no ÁKRON',
                                        textAlign: TextAlign.center,
                                        style: textos.titleLarge,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Acompanhe os seus estoques.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: c.textoSuave,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    FeedbackBox.aviso(_aviso),
                                    if (_erro != null)
                                      FeedbackBox.erros([_erro!]),
                                    _Rotulo('Usuário', c.textoSuave),
                                    Semantics(
                                      label: 'Usuário',
                                      child: TextFormField(
                                        controller: _loginCtrl,
                                        maxLength: 50,
                                        decoration: const InputDecoration(
                                          hintText: 'usuario.nome',
                                          counterText: '',
                                        ),
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [
                                          AutofillHints.username,
                                        ],
                                        autocorrect: false,
                                        validator: (v) =>
                                            (v == null || v.trim().isEmpty)
                                            ? 'Informe o usuário.'
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _Rotulo('Senha', c.textoSuave),
                                    Semantics(
                                      label: 'Senha',
                                      child: TextFormField(
                                        controller: _senhaCtrl,
                                        obscureText: !_senhaVisivel,
                                        maxLength: 128,
                                        autofillHints: const [
                                          AutofillHints.password,
                                        ],
                                        decoration: InputDecoration(
                                          hintText: '••••••••',
                                          counterText: '',
                                          suffixIcon: IconButton(
                                            tooltip: _senhaVisivel
                                                ? 'Ocultar senha'
                                                : 'Mostrar senha',
                                            icon: Icon(
                                              _senhaVisivel
                                                  ? Icons
                                                        .visibility_off_outlined
                                                  : Icons.visibility_outlined,
                                              size: 20,
                                            ),
                                            onPressed: () => setState(
                                              () => _senhaVisivel =
                                                  !_senhaVisivel,
                                            ),
                                          ),
                                        ),
                                        onFieldSubmitted: (_) => _entrar(),
                                        validator: (v) =>
                                            (v == null || v.isEmpty)
                                            ? 'Informe a senha.'
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 22),
                                    BotaoPrincipal(
                                      texto: 'Entrar',
                                      ocupado: _carregando,
                                      aoPressionar: _entrar,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Acesso restrito a usuários autorizados.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: c.textoFraco,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            const ConexaoServidor(),
                            if (!largo) ...[
                              const SizedBox(height: 22),
                              infoSistema,
                            ],
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 28, 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Tooltip(
                            message: 'Sobre o ÁKRON',
                            child: OutlinedButton(
                              onPressed: _mostrarAjuda,
                              style: OutlinedButton.styleFrom(
                                shape: const CircleBorder(),
                                minimumSize: const Size(42, 42),
                                padding: EdgeInsets.zero,
                                backgroundColor: c.fundoCard,
                              ),
                              child: Text(
                                '?',
                                semanticsLabel: 'Sobre o ÁKRON',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                  color: c.texto,
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (largo)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: infoSistema,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rótulo acima de um campo de texto.
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto, this.cor);

  final String texto;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        texto,
        style: TextStyle(color: cor, fontSize: 13, fontWeight: FontWeight.w500),
      ),
    );
  }
}
