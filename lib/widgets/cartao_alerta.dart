import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/alerta.dart';
import '../models/sensor.dart';
import '../theme/cores.dart';
import 'feedback_box.dart';
import 'status_badge.dart';

final _dataHora = DateFormat('dd/MM/yyyy HH:mm:ss');

/// Cartão de um alerta — equivale a partials/cartao_alerta.php: gravidade e
/// etapa, mensagem, estoque e sensor, horário, valor x limite e, ao expandir,
/// os detalhes do atendimento. Com [aoReconhecer]/[aoResolver] (administrador
/// e alerta não resolvido) mostra as ações.
class CartaoAlerta extends StatefulWidget {
  const CartaoAlerta({
    super.key,
    required this.alerta,
    this.aoReconhecer,
    this.aoResolver,
  });

  final Alerta alerta;
  final Future<void> Function()? aoReconhecer;
  final Future<void> Function(String observacoes)? aoResolver;

  @override
  State<CartaoAlerta> createState() => _CartaoAlertaState();
}

class _CartaoAlertaState extends State<CartaoAlerta> {
  final _observacoes = TextEditingController();
  bool _ocupado = false;

  @override
  void dispose() {
    _observacoes.dispose();
    super.dispose();
  }

  Future<void> _executar(Future<void> Function() acao) async {
    setState(() => _ocupado = true);
    try {
      await acao();
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final a = widget.alerta;
    final unidade = a.sensorTipo.unidade;
    final corBorda = switch (a.severidade) {
      Severidade.critico => c.erro,
      Severidade.atencao => c.alerta,
      Severidade.info => c.primaria,
    };
    final dias = a.diasParaExclusao();
    final podeAgir =
        !a.resolvido &&
        (widget.aoReconhecer != null || widget.aoResolver != null);
    final estiloLinha = TextStyle(color: c.texto, fontSize: 14, height: 1.45);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: a.criticoPendente
            ? Color.alphaBlend(c.erroFundo, c.fundoCard)
            : c.fundoCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.borda),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: corBorda, width: 4)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusBadge.severidade(a.severidade),
                  StatusBadge.statusAlerta(a.status),
                  if (a.criticoPendente)
                    Text(
                      'Requer atenção imediata',
                      style: TextStyle(
                        color: c.erro,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                a.mensagem,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                  color: c.texto,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${a.estoqueNome ?? ''} · ${a.sensorNome ?? ''}',
                style: estiloLinha,
              ),
              const SizedBox(height: 4),
              Text(_dataHora.format(a.criadoEm), style: estiloLinha),
              const SizedBox(height: 4),
              if (a.valor != null || a.limiteUltrapassado != null)
                Text.rich(
                  TextSpan(
                    style: estiloLinha,
                    children: [
                      const TextSpan(text: 'Valor registrado: '),
                      TextSpan(
                        text: a.valor == null
                            ? 'Não informado'
                            : formatarComUnidade(a.valor!, unidade),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text:
                            ' · Limite ultrapassado: ${a.limiteUltrapassado == null ? 'Não informado' : formatarComUnidade(a.limiteUltrapassado!, unidade)}',
                      ),
                    ],
                  ),
                )
              else
                Text(
                  'Registro manual, sem leitura associada.',
                  style: TextStyle(color: c.textoSuave, fontSize: 13),
                ),
              if (dias != null && dias <= diasAvisoExclusaoDeAlertas) ...[
                const SizedBox(height: 10),
                FeedbackBox.aviso(
                  dias == 0
                      ? 'Este alerta será excluído automaticamente hoje.'
                      : 'Este alerta será excluído automaticamente em $dias dia(s).',
                ),
              ],
              const SizedBox(height: 6),
              Divider(height: 1, color: c.borda),
              // Material próprio: o efeito de toque aparece sobre o cartão.
              Material(
                type: MaterialType.transparency,
                child: Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    controlAffinity: ListTileControlAffinity.leading,
                    iconColor: c.link,
                    collapsedIconColor: c.link,
                    title: Text(
                      'Detalhes da ocorrência #${a.id}',
                      style: TextStyle(
                        color: c.link,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    children: [
                      _Detalhe(
                        'Origem',
                        a.automatico ? 'Automática' : 'Manual',
                      ),
                      _Detalhe(
                        'Reconhecimento',
                        a.reconhecidoEm == null
                            ? 'Ainda não reconhecido'
                            : '${_dataHora.format(a.reconhecidoEm!)} · ${a.reconhecidoPor ?? 'Usuário indisponível'}',
                      ),
                      _Detalhe(
                        'Normalização',
                        a.normalizadoEm == null
                            ? 'Não registrada'
                            : _dataHora.format(a.normalizadoEm!),
                      ),
                      _Detalhe(
                        'Resolução',
                        a.resolvidoEm == null
                            ? 'Não registrada'
                            : '${_dataHora.format(a.resolvidoEm!)} · ${a.resolvidoPor ?? 'Usuário indisponível'}',
                      ),
                      if (a.automatico &&
                          a.resolvido &&
                          a.normalizadoEm == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: FeedbackBox.aviso(
                            'Atendimento concluído; condição ambiental ainda não normalizada.',
                          ),
                        ),
                      _Detalhe(
                        'Observações',
                        a.observacoes ?? 'Nenhuma observação registrada.',
                      ),
                      if (podeAgir) ...[
                        const SizedBox(height: 10),
                        if (a.status == StatusAlerta.pendente &&
                            widget.aoReconhecer != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: OutlinedButton(
                              onPressed: _ocupado
                                  ? null
                                  : () => _executar(widget.aoReconhecer!),
                              child: const Text('Reconhecer'),
                            ),
                          ),
                        if (widget.aoResolver != null) ...[
                          TextField(
                            controller: _observacoes,
                            maxLength: 1000,
                            minLines: 2,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Observações (opcional)',
                              hintText:
                                  'Registre informações adicionais, se necessário',
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton(
                            onPressed: _ocupado
                                ? null
                                : () => _executar(
                                    () => widget.aoResolver!(_observacoes.text),
                                  ),
                            child: const Text('Resolver alerta'),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Detalhe extends StatelessWidget {
  const _Detalhe(this.rotulo, this.texto);

  final String rotulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Text.rich(
        TextSpan(
          style: TextStyle(color: c.texto, fontSize: 13.5, height: 1.45),
          children: [
            TextSpan(
              text: '$rotulo: ',
              style: TextStyle(color: c.textoSuave),
            ),
            TextSpan(text: texto),
          ],
        ),
      ),
    );
  }
}
