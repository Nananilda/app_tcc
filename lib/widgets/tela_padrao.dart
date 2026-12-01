import 'package:flutter/material.dart';

import '../navegacao/modulos.dart';
import '../theme/cores.dart';
import 'akron_logo.dart';
import 'topbar.dart';

/// Versão e descrição exibidas no rodapé e na tela de login — as mesmas
/// constantes APP_VERSAO e APP_DESCRICAO do sistema web (app/config/app.php).
const String versaoSistema = '3.1';
const String descricaoSistema = 'Monitoramento Ambiental de Estoques';

/// Moldura comum às telas autenticadas: cabeçalho com a trilha, área rolável
/// centralizada com largura máxima e a assinatura da marca no rodapé
/// (equivale a cabecalho.php + `.container` + rodape.php do sistema web).
class TelaPadrao extends StatelessWidget {
  const TelaPadrao({
    super.key,
    required this.children,
    this.modulo,
    this.tituloPagina,
    this.larguraMaxima = 1120,
    this.aoAtualizar,
  });

  /// Conteúdo da tela, de cima para baixo.
  final List<Widget> children;

  /// Módulo da tela (trilha e cor de destaque); nulo apenas no painel.
  final ModuloAkron? modulo;

  /// Nome da página na trilha (padrão: título do módulo).
  final String? tituloPagina;

  /// Largura máxima do conteúdo.
  final double larguraMaxima;

  /// Se informado, habilita "puxar para atualizar".
  final Future<void> Function()? aoAtualizar;

  @override
  Widget build(BuildContext context) {
    final largura = MediaQuery.sizeOf(context).width;
    final margem = largura < 600 ? 14.0 : 24.0;

    Widget conteudo = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(margem, largura < 600 ? 18 : 28, margem, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: larguraMaxima),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [...children, const RodapeMarca()],
          ),
        ),
      ),
    );

    if (aoAtualizar != null) {
      conteudo = RefreshIndicator(onRefresh: aoAtualizar!, child: conteudo);
    }

    return Scaffold(
      appBar: Topbar(modulo: modulo, tituloPagina: tituloPagina),
      body: SafeArea(child: conteudo),
    );
  }
}

/// Assinatura da marca no fim das telas: "ÁKRON · Monitoramento Ambiental de
/// Estoques · v3.1".
class RodapeMarca extends StatelessWidget {
  const RodapeMarca({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Padding(
      padding: const EdgeInsets.only(top: 36, bottom: 8),
      child: Center(
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            AkronLogo.simbolo(altura: 14, cor: c.textoFraco),
            Text(
              'ÁKRON · $descricaoSistema · v$versaoSistema',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.textoFraco),
            ),
          ],
        ),
      ),
    );
  }
}
