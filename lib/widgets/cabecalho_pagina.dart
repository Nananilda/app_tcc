import 'package:flutter/material.dart';

import '../navegacao/modulos.dart';
import '../navegacao/navegacao.dart';
import '../theme/cores.dart';

/// Ícone do módulo em um quadrado com a cor de destaque (como no web).
class IconeModulo extends StatelessWidget {
  const IconeModulo({
    super.key,
    required this.icone,
    required this.cor,
    this.tamanho = 38,
  });

  final IconData icone;
  final Color cor;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        color: Color.alphaBlend(cor.withValues(alpha: 0.14), c.fundoCard),
        borderRadius: BorderRadius.circular(tamanho * 0.28),
        border: Border.all(color: cor.withValues(alpha: 0.32)),
        boxShadow: [
          BoxShadow(color: cor.withValues(alpha: 0.18), blurRadius: 14),
        ],
      ),
      child: Icon(icone, color: cor, size: tamanho * 0.5),
    );
  }
}

/// Cabeçalho de uma página interna (`.page-header` do web): ícone do módulo,
/// título, descrição e ações (Voltar e a ação principal), com uma linha
/// divisória abaixo.
class CabecalhoPagina extends StatelessWidget {
  const CabecalhoPagina({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.modulo,
    this.acoes = const [],
    this.extra,
  });

  final String titulo;
  final String? subtitulo;
  final ModuloAkron? modulo;

  /// Botões à direita (computador) ou abaixo do título (celular).
  final List<Widget> acoes;

  /// Conteúdo opcional ao lado do título (ex.: selo "Atualização a cada 15 s").
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final textos = Theme.of(context).textTheme;
    final largo = MediaQuery.sizeOf(context).width >= 760;

    final blocoTitulo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (modulo != null) ...[
              IconeModulo(icone: modulo!.icone, cor: modulo!.acento(context)),
              const SizedBox(width: 12),
            ],
            Flexible(
              child: Semantics(
                header: true,
                child: Text(titulo, style: textos.headlineSmall),
              ),
            ),
          ],
        ),
        if (subtitulo != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitulo!,
            style: textos.bodyMedium?.copyWith(
              color: c.textoSuave,
              height: 1.45,
            ),
          ),
        ],
      ],
    );

    final botoes = Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [?extra, ...acoes],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.borda)),
      ),
      child: largo
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: blocoTitulo),
                if (acoes.isNotEmpty || extra != null) ...[
                  const SizedBox(width: 20),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: botoes,
                  ),
                ],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                blocoTitulo,
                if (acoes.isNotEmpty || extra != null) ...[
                  const SizedBox(height: 14),
                  botoes,
                ],
              ],
            ),
    );
  }
}

/// Botão "Voltar" padrão: volta à tela de origem ou, sem origem, a [padrao].
class BotaoVoltar extends StatelessWidget {
  const BotaoVoltar({super.key, required this.padrao, this.rotulo = 'Voltar'});

  final String padrao;
  final String rotulo;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => voltar(context, padrao: padrao),
      icon: const Icon(Icons.arrow_back, size: 17),
      label: Text(rotulo),
    );
  }
}

/// Botão "Cancelar" padrão dos formulários.
class BotaoCancelar extends StatelessWidget {
  const BotaoCancelar({super.key, required this.padrao});

  final String padrao;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: () => voltar(context, padrao: padrao),
      child: const Text('Cancelar'),
    );
  }
}

/// Selo de texto pequeno (ex.: "Atualização a cada 15 s", "Demonstração").
class SeloTexto extends StatelessWidget {
  const SeloTexto(this.texto, {super.key, this.icone});

  final String texto;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.fundoCardAlt,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: c.borda),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[
            Icon(icone, size: 13, color: c.textoSuave),
            const SizedBox(width: 5),
          ],
          Text(
            texto,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: c.textoSuave,
            ),
          ),
        ],
      ),
    );
  }
}
