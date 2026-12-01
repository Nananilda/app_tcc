import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/cores.dart';
import 'section_card.dart';

/// Campo de data com calendário (equivale ao `<input type="date">` do web).
class CampoData extends StatelessWidget {
  const CampoData({
    super.key,
    required this.rotulo,
    required this.valor,
    required this.aoMudar,
    this.primeira,
    this.ultima,
  });

  final String rotulo;
  final DateTime? valor;
  final ValueChanged<DateTime?> aoMudar;
  final DateTime? primeira;
  final DateTime? ultima;

  Future<void> _escolher(BuildContext context) async {
    final hoje = DateTime.now();
    final escolhida = await showDatePicker(
      context: context,
      initialDate: valor ?? hoje,
      firstDate: primeira ?? DateTime(2020),
      lastDate: ultima ?? DateTime(hoje.year + 1, 12, 31),
      helpText: rotulo,
      cancelText: 'Cancelar',
      confirmText: 'OK',
    );
    if (escolhida != null) aoMudar(escolhida);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _escolher(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: rotulo,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 11,
          ),
          suffixIcon: valor == null
              ? Icon(
                  Icons.calendar_today_outlined,
                  size: 17,
                  color: c.textoSuave,
                )
              : IconButton(
                  tooltip: 'Limpar data',
                  icon: Icon(Icons.close, size: 17, color: c.textoSuave),
                  onPressed: () => aoMudar(null),
                ),
        ),
        child: Text(
          valor == null
              ? 'dd/mm/aaaa'
              : DateFormat('dd/MM/yyyy').format(valor!),
          style: TextStyle(
            fontSize: 14.5,
            color: valor == null ? c.textoFraco : c.texto,
          ),
        ),
      ),
    );
  }
}

/// Cartão de filtros (`.form-filtros` do web): campos lado a lado que quebram
/// de linha conforme a largura e, embaixo, os botões.
class CartaoFiltros extends StatelessWidget {
  const CartaoFiltros({
    super.key,
    required this.campos,
    this.acoes = const [],
    this.larguraCampo = 210,
  });

  final List<Widget> campos;
  final List<Widget> acoes;
  final double larguraCampo;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(18),
      child: LayoutBuilder(
        builder: (context, restricoes) {
          final largura = restricoes.maxWidth;
          // Em celulares cada campo ocupa a linha toda.
          final colunas = (largura / larguraCampo).floor().clamp(1, 5);
          final w = colunas == 1
              ? largura
              : (largura - 14 * (colunas - 1)) / colunas;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 16,
                children: [
                  for (final campo in campos) SizedBox(width: w, child: campo),
                ],
              ),
              if (acoes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(spacing: 10, runSpacing: 10, children: acoes),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Título de um grupo de campos dentro de um formulário, com borda
/// (`<fieldset><legend>` do web).
class GrupoCampos extends StatelessWidget {
  const GrupoCampos({super.key, required this.titulo, required this.children});

  final String titulo;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.borda),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: c.textoSuave,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

/// Dois (ou mais) campos lado a lado no computador e empilhados no celular.
class LinhaResponsiva extends StatelessWidget {
  const LinhaResponsiva({
    super.key,
    required this.filhos,
    this.larguraMinima = 240,
    this.espaco = 14,
  });

  final List<Widget> filhos;
  final double larguraMinima;
  final double espaco;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, restricoes) {
        final cabe =
            restricoes.maxWidth >=
            larguraMinima * filhos.length + espaco * (filhos.length - 1);
        if (!cabe) {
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
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < filhos.length; i++) ...[
              if (i > 0) SizedBox(width: espaco),
              Expanded(child: filhos[i]),
            ],
          ],
        );
      },
    );
  }
}
