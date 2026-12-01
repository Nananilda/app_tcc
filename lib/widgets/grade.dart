import 'package:flutter/material.dart';

import '../theme/cores.dart';

/// Grade responsiva: distribui [filhos] em colunas de largura igual conforme a
/// largura disponível (como as grades CSS do web), com cartões da mesma
/// linha na mesma altura.
class GradeResponsiva extends StatelessWidget {
  const GradeResponsiva({
    super.key,
    required this.filhos,
    this.larguraMinima = 300,
    this.maximoColunas = 3,
    this.espaco = 16,
  });

  final List<Widget> filhos;

  /// Largura mínima de cada coluna antes de reduzir o número de colunas.
  final double larguraMinima;
  final int maximoColunas;
  final double espaco;

  @override
  Widget build(BuildContext context) {
    if (filhos.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, restricoes) {
        final largura = restricoes.maxWidth;
        var colunas = ((largura + espaco) / (larguraMinima + espaco)).floor();
        colunas = colunas.clamp(1, maximoColunas);
        if (colunas == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < filhos.length; i++) ...[
                if (i > 0) SizedBox(height: espaco),
                filhos[i],
              ],
            ],
          );
        }
        final linhas = <Widget>[];
        for (var i = 0; i < filhos.length; i += colunas) {
          final daLinha = filhos.sublist(
            i,
            (i + colunas).clamp(0, filhos.length),
          );
          linhas.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < colunas; j++) ...[
                    if (j > 0) SizedBox(width: espaco),
                    Expanded(
                      child: j < daLinha.length
                          ? daLinha[j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < linhas.length; i++) ...[
              if (i > 0) SizedBox(height: espaco),
              linhas[i],
            ],
          ],
        );
      },
    );
  }
}

/// Par rótulo/valor (lista de dados `<dl>` do web). Em telas estreitas o
/// rótulo fica acima do valor.
class LinhaDado extends StatelessWidget {
  const LinhaDado({
    super.key,
    required this.rotulo,
    this.valor,
    this.texto,
    this.larguraRotulo = 140,
  }) : assert(valor != null || texto != null);

  final String rotulo;
  final Widget? valor;
  final String? texto;
  final double larguraRotulo;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final conteudo =
        valor ??
        Text(
          texto!,
          style: TextStyle(color: c.texto, fontSize: 14, height: 1.4),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: larguraRotulo,
            child: Text(
              rotulo,
              style: TextStyle(color: c.textoSuave, fontSize: 13, height: 1.45),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: conteudo),
          ),
        ],
      ),
    );
  }
}

/// Texto pequeno de apoio (`.texto-auxiliar` do web).
class TextoAuxiliar extends StatelessWidget {
  const TextoAuxiliar(this.texto, {super.key, this.italico = false});

  final String texto;
  final bool italico;

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      style: TextStyle(
        color: context.cores.textoSuave,
        fontSize: 12.5,
        height: 1.45,
        fontStyle: italico ? FontStyle.italic : null,
      ),
    );
  }
}
