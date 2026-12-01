import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../navegacao/modulos.dart';
import '../state/app_state.dart';
import '../theme/cores.dart';
import 'akron_logo.dart';
import 'avatar_usuario.dart';

/// Cabeçalho comum das telas internas — equivale a partials/cabecalho.php do
/// sistema web: marca (leva ao painel), trilha "Painel / Grupo / Página",
/// conta do usuário (leva às Configurações pessoais), engrenagem e "Sair".
class Topbar extends StatelessWidget implements PreferredSizeWidget {
  const Topbar({super.key, this.modulo, this.tituloPagina});

  /// Módulo da tela atual; nulo no painel (que não mostra a trilha).
  final ModuloAkron? modulo;

  /// Nome da página na trilha (padrão: o título do módulo).
  final String? tituloPagina;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final usuario = app.usuarioLogado;
    final c = context.cores;
    final largura = MediaQuery.sizeOf(context).width;
    final largo = largura >= 900;
    final medio = largura >= 600;
    final ehPainel = modulo == null;
    final pagina = tituloPagina ?? modulo?.titulo ?? 'Painel';

    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 64,
      titleSpacing: medio ? 24 : 12,
      backgroundColor: c.fundoCard,
      surfaceTintColor: Colors.transparent,
      shape: Border(bottom: BorderSide(color: c.borda)),
      title: Row(
        children: [
          Semantics(
            button: true,
            label: 'ÁKRON: ir para o painel',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => context.go('/painel'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AkronLogo.simbolo(altura: 28),
                    if (medio || ehPainel) ...[
                      const SizedBox(width: 10),
                      const AkronLogo.nome(altura: 12),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (!ehPainel) ...[
            if (medio)
              Container(
                width: 1,
                height: 28,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                color: c.borda,
              )
            else
              const SizedBox(width: 8),
            Expanded(
              child: _Trilha(
                grupo: modulo!.grupo.titulo,
                pagina: pagina,
                completa: largo,
              ),
            ),
          ] else
            const Spacer(),
        ],
      ),
      actions: [
        if (usuario != null) ...[
          Semantics(
            button: true,
            label: 'Configurações pessoais de ${usuario.nome}',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(100),
              onTap: () => context.push('/perfil'),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AvatarUsuario(
                      nome: usuario.nome,
                      foto: usuario.foto,
                      tamanho: 34,
                    ),
                    if (largo) ...[
                      const SizedBox(width: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              usuario.nome,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: c.texto,
                                height: 1.2,
                              ),
                            ),
                            Text(
                              usuario.tipo.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.textoFraco,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _BotaoRedondo(
            icone: Icons.settings_outlined,
            dica: 'Configurações pessoais',
            ativo: modulo == ModuloAkron.pessoal,
            aoTocar: () => context.push('/perfil'),
          ),
          const SizedBox(width: 8),
          _BotaoSair(compacto: !medio),
        ],
        SizedBox(width: medio ? 20 : 10),
      ],
    );
  }
}

/// Trilha de orientação: "← Painel / Grupo / Página" (em telas estreitas,
/// "← Página").
class _Trilha extends StatelessWidget {
  const _Trilha({
    required this.grupo,
    required this.pagina,
    required this.completa,
  });

  final String grupo;
  final String pagina;
  final bool completa;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final separador = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text('/', style: TextStyle(color: c.textoFraco, fontSize: 13)),
    );
    return Semantics(
      container: true,
      label: 'Onde você está',
      child: Row(
        children: [
          if (completa)
            Tooltip(
              message: 'Voltar ao painel',
              child: OutlinedButton.icon(
                onPressed: () => context.go('/painel'),
                icon: const Icon(Icons.arrow_back, size: 15),
                label: const Text('Painel'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  foregroundColor: c.textoSuave,
                  side: BorderSide(color: c.borda),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Voltar ao painel',
              onPressed: () => context.go('/painel'),
              icon: Icon(Icons.arrow_back, size: 17, color: c.textoSuave),
              style: IconButton.styleFrom(
                fixedSize: const Size(34, 34),
                minimumSize: const Size(34, 34),
                side: BorderSide(color: c.borda),
                shape: const CircleBorder(),
              ),
            ),
          if (completa) ...[
            separador,
            Text(grupo, style: TextStyle(color: c.textoSuave, fontSize: 13)),
            separador,
          ] else
            const SizedBox(width: 8),
          Flexible(
            child: Text(
              pagina,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.texto,
                fontSize: completa ? 13 : 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotaoRedondo extends StatelessWidget {
  const _BotaoRedondo({
    required this.icone,
    required this.dica,
    required this.aoTocar,
    this.ativo = false,
  });

  final IconData icone;
  final String dica;
  final VoidCallback aoTocar;
  final bool ativo;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final destaque = ModuloAkron.pessoal.acento(context);
    return IconButton(
      tooltip: dica,
      icon: Icon(icone, size: 19, color: ativo ? destaque : c.textoSuave),
      style: IconButton.styleFrom(
        fixedSize: const Size(38, 38),
        side: BorderSide(color: ativo ? destaque : c.borda),
        backgroundColor: ativo ? destaque.withValues(alpha: 0.10) : null,
        shape: const CircleBorder(),
      ),
      onPressed: aoTocar,
    );
  }
}

/// "Sair": encerra a sessão no servidor e volta ao login.
class _BotaoSair extends StatelessWidget {
  const _BotaoSair({required this.compacto});

  final bool compacto;

  Future<void> _sair(BuildContext context) async {
    final app = context.read<AppState>();
    final roteador = GoRouter.of(context);
    await app.logout();
    roteador.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    if (compacto) {
      return IconButton(
        tooltip: 'Sair',
        icon: Icon(Icons.logout, size: 18, color: c.textoSuave),
        style: IconButton.styleFrom(
          fixedSize: const Size(38, 38),
          side: BorderSide(color: c.borda),
          shape: const CircleBorder(),
        ),
        onPressed: () => _sair(context),
      );
    }
    return Tooltip(
      message: 'Encerrar sessão',
      child: OutlinedButton.icon(
        onPressed: () => _sair(context),
        icon: const Icon(Icons.logout, size: 16),
        label: const Text('Sair'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 38),
          foregroundColor: c.textoSuave,
          side: BorderSide(color: c.borda),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }
}
