import 'package:flutter/material.dart';

import '../theme/cores.dart';

/// Tabela de dados com o visual do sistema web (cabeçalho cinza, linhas com
/// divisória). Em telas estreitas, como no web, cada linha vira um cartão
/// com os rótulos das colunas à esquerda.
///
/// ```dart
/// TabelaDados(
///   colunas: ['Sensor', 'Estoque'],
///   linhas: [[Text('Sensor A'), Text('Galpão 1')]],
/// )
/// ```
class TabelaDados extends StatelessWidget {
  const TabelaDados({
    super.key,
    required this.colunas,
    required this.linhas,
    this.centralizar = const {},
    this.larguraCartoes = 600,
  });

  /// Títulos das colunas.
  final List<String> colunas;

  /// Cada item é uma linha: um widget por coluna, na mesma ordem de [colunas].
  final List<List<Widget>> linhas;

  /// Índices das colunas numéricas, que ficam alinhadas à direita.
  final Set<int> centralizar;

  /// Abaixo desta largura, as linhas viram cartões.
  final double larguraCartoes;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;

    return LayoutBuilder(
      builder: (context, restricoes) {
        if (restricoes.maxWidth < larguraCartoes) {
          return Column(
            children: [
              for (final linha in linhas)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: c.fundoCard,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.borda),
                  ),
                  child: Column(
                    children: [
                      for (
                        var i = 0;
                        i < colunas.length && i < linha.length;
                        i++
                      )
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 112,
                                child: Text(
                                  colunas[i],
                                  style: TextStyle(
                                    color: c.textoSuave,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                // Align: selos e botões mantêm a largura natural.
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: DefaultTextStyle.merge(
                                    style: TextStyle(
                                      color: c.texto,
                                      fontSize: 13.5,
                                    ),
                                    child: linha[i],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              // A tabela ocupa pelo menos a largura do cartão
              constraints: BoxConstraints(minWidth: restricoes.maxWidth),
              child: DataTable(
                headingRowHeight: 46,
                dataRowMinHeight: 48,
                dataRowMaxHeight: double.infinity,
                columnSpacing: 26,
                horizontalMargin: 14,
                dividerThickness: 1,
                headingRowColor: WidgetStatePropertyAll(c.fundoCardAlt),
                headingTextStyle: TextStyle(
                  color: c.textoSuave,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                dataTextStyle: TextStyle(color: c.texto, fontSize: 13.5),
                border: TableBorder(
                  horizontalInside: BorderSide(color: c.borda),
                ),
                columns: [
                  for (var i = 0; i < colunas.length; i++)
                    DataColumn(
                      label: Text(colunas[i]),
                      numeric: centralizar.contains(i),
                    ),
                ],
                rows: [
                  for (final linha in linhas)
                    DataRow(
                      cells: [
                        for (final celula in linha)
                          DataCell(
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: celula,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
