import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/painel.dart';
import '../models/sensor.dart';
import '../theme/cores.dart';
import 'status_badge.dart';

final _dataHora = DateFormat('dd/MM/yyyy HH:mm:ss');

/// Cartão com a leitura ATUAL de um sensor (Monitoramento e detalhes do
/// estoque): valor, comunicação, condição ambiental, data real da leitura,
/// origem do dado e limites. Um sensor sem comunicação nunca aparece como
/// "Normal": mostra a "Última condição" registrada.
class CartaoLeituraAtual extends StatelessWidget {
  const CartaoLeituraAtual({super.key, required this.atual, this.aoTocar});

  final ValorAtual atual;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final a = atual;
    final unidade = a.tipo.unidade;
    final desatualizada = a.valor != null && !a.online && !a.inativo;
    final pequeno = TextStyle(
      color: c.textoSuave,
      fontSize: 12.5,
      height: 1.45,
    );

    final conteudo = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            a.nome,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: c.texto,
            ),
          ),
          const SizedBox(height: 4),
          Text('${a.tipo.label} · ${a.estoqueNome}', style: pequeno),
          const SizedBox(height: 10),
          Text(
            a.valor == null
                ? 'Sem leitura'
                : formatarComUnidade(a.valor!, unidade),
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.w700,
              fontSize: a.valor == null ? 18 : 24,
              color: c.texto,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusBadge.comunicacao(a.inativo ? 'inativo' : a.comunicacao),
              if (a.situacao != null)
                a.online
                    ? StatusBadge.situacao(a.situacao)
                    : StatusBadge.situacao(
                        a.situacao,
                        prefixo: 'Última condição: ',
                      ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            a.lidoEm == null
                ? 'Aguardando a primeira leitura.'
                : 'Leitura atual: ${_dataHora.format(a.lidoEm!)}${desatualizada || a.inativo ? ' · desatualizada' : ''}',
            style: pequeno,
          ),
          if (a.lidoEm != null) ...[
            const SizedBox(height: 4),
            Text('Origem do dado: ${rotuloOrigem(a.origem)}', style: pequeno),
          ],
          if (a.limites.resumo(unidade) case final limites?) ...[
            const SizedBox(height: 4),
            Text(limites, style: pequeno),
          ],
        ],
      ),
    );

    return Material(
      color: c.fundoCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.borda),
      ),
      clipBehavior: Clip.antiAlias,
      child: aoTocar == null
          ? conteudo
          : InkWell(onTap: aoTocar, child: conteudo),
    );
  }
}
