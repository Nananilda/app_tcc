import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/sensor.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/botoes.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_selecao.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/section_card.dart';
import '../../widgets/tela_padrao.dart';

/// Desativar sensor — equivale a excluir_sensores.php (modo desativar):
/// interrompe o recebimento de leituras e preserva o histórico. Confirmação em
/// duas etapas: o primeiro toque mostra as consequências; o segundo confirma.
class SensorDesativarScreen extends StatefulWidget {
  const SensorDesativarScreen({super.key, required this.id});

  final int id;

  @override
  State<SensorDesativarScreen> createState() => _SensorDesativarScreenState();
}

class _SensorDesativarScreenState extends State<SensorDesativarScreen> {
  int? _sensorId;
  bool _confirmando = false;
  bool _enviando = false;
  ResultadoOperacao? _resultado;

  @override
  void initState() {
    super.initState();
    _sensorId = widget.id;
    context.read<AppState>().carregarSensores();
  }

  Future<void> _desativar() async {
    if (_sensorId == null) return;
    setState(() => _enviando = true);
    final r = await context.read<AppState>().definirStatusSensor(
      _sensorId!,
      ativo: false,
    );
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _confirmando = false;
    });
    if (r.temErro) {
      setState(() => _resultado = r);
      return;
    }
    voltar(context, padrao: '/sensores/gestao', mensagem: r.mensagem);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final sensores = app.sensores;
    final Sensor? selecionado = sensores
        .where((s) => s.id == _sensorId)
        .firstOrNull;

    return TelaPadrao(
      modulo: ModuloAkron.sensores,
      tituloPagina: 'Desativar sensor',
      larguraMaxima: 860,
      children: [
        const CabecalhoPagina(
          titulo: 'Desativar sensor',
          subtitulo:
              'Leituras e alertas serão preservados. Sensores inativos não recebem novas leituras.',
          modulo: ModuloAkron.sensores,
        ),
        AreaFeedback(resultado: _resultado),
        SectionCard(
          corBorda: c.erroBorda,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampoSelecao<int>(
                rotulo: 'Sensor *',
                valor: selecionado?.id,
                dica: 'Selecione o sensor',
                itens: [
                  for (final s in sensores)
                    DropdownMenuItem(
                      value: s.id,
                      child: Text(
                        '${s.nome} · ${s.estoqueNome ?? ''} (${s.status.chave})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _sensorId = v;
                  _confirmando = false;
                }),
              ),
              if (selecionado != null && !selecionado.ativo) ...[
                const SizedBox(height: 12),
                FeedbackBox.aviso('Este sensor já está inativo.'),
              ],
              if (_confirmando) ...[
                const SizedBox(height: 16),
                FeedbackBox.aviso(
                  'Desativar o sensor selecionado? O recebimento de dados será interrompido. '
                  'Todos os históricos serão preservados.',
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (!_confirmando)
                    OutlinedButton(
                      onPressed: selecionado == null || !selecionado.ativo
                          ? null
                          : () => setState(() => _confirmando = true),
                      child: const Text('Desativar sensor'),
                    )
                  else
                    BotaoPerigo(
                      texto: 'Confirmar desativação',
                      ocupado: _enviando,
                      aoPressionar: _desativar,
                    ),
                  if (_confirmando)
                    OutlinedButton(
                      onPressed: () => setState(() => _confirmando = false),
                      child: const Text('Cancelar'),
                    )
                  else
                    const BotaoCancelar(padrao: '/sensores/gestao'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
